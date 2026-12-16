$ErrorActionPreference = "Stop"

$baseUrl = [Uri]"http://127.0.0.1:4000"
$topic = "la:counter:t1-acceptance"

Add-Type -AssemblyName System.Net.Http

function Receive-WebSocketText {
    param([System.Net.WebSockets.ClientWebSocket]$Socket)

    $buffer = New-Object byte[] 8192
    $builder = [Text.StringBuilder]::new()

    do {
        $result = $Socket.ReceiveAsync(
            [ArraySegment[byte]]::new($buffer),
            [Threading.CancellationToken]::None
        ).GetAwaiter().GetResult()

        if ($result.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close) {
            throw "Phoenix websocket closed before the expected message arrived."
        }

        [void]$builder.Append([Text.Encoding]::UTF8.GetString($buffer, 0, $result.Count))
    } while (-not $result.EndOfMessage)

    $builder.ToString()
}

function Send-WebSocketText {
    param(
        [System.Net.WebSockets.ClientWebSocket]$Socket,
        [string]$Text
    )

    $bytes = [Text.Encoding]::UTF8.GetBytes($Text)
    $segment = [ArraySegment[byte]]::new($bytes)
    [void]$Socket.SendAsync(
        $segment,
        [System.Net.WebSockets.WebSocketMessageType]::Text,
        $true,
        [Threading.CancellationToken]::None
    ).GetAwaiter().GetResult()
}

function New-DemoWebSocket {
    param(
        [string]$Cookie,
        [string]$CsrfToken
    )

    $socket = [System.Net.WebSockets.ClientWebSocket]::new()
    $socket.Options.SetRequestHeader("Cookie", $Cookie)
    $query = "vsn=2.0.0&_csrf_token=$([Uri]::EscapeDataString($CsrfToken))"
    [void]$socket.ConnectAsync(
        [Uri]"ws://127.0.0.1:4000/live-angular/websocket?$query",
        [Threading.CancellationToken]::None
    ).GetAwaiter().GetResult()
    $socket
}

function Invoke-JsonPost {
    param([string]$Path, [string]$Body, [string]$CsrfToken)

    $request = [System.Net.Http.HttpRequestMessage]::new(
        [System.Net.Http.HttpMethod]::Post,
        [Uri]"$($baseUrl.AbsoluteUri.TrimEnd('/'))$Path"
    )
    $request.Headers.Add("x-csrf-token", $CsrfToken)
    $request.Content = [System.Net.Http.StringContent]::new($Body, [Text.Encoding]::UTF8, "application/json")
    $http.SendAsync($request).GetAwaiter().GetResult()
}

$cookieContainer = [System.Net.CookieContainer]::new()
$handler = [System.Net.Http.HttpClientHandler]::new()
$handler.CookieContainer = $cookieContainer
$handler.UseCookies = $true
$http = [System.Net.Http.HttpClient]::new($handler)

try {
    $csrfUri = [Uri]"$($baseUrl.AbsoluteUri.TrimEnd('/'))/api/auth/csrf"
    $sessionResponse = $http.GetAsync($csrfUri).GetAwaiter().GetResult()
    if (-not $sessionResponse.IsSuccessStatusCode) {
        throw "CSRF bootstrap failed with HTTP $([int]$sessionResponse.StatusCode)."
    }

    $sessionBody = $sessionResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
    if ([string]::IsNullOrWhiteSpace($sessionBody.csrf_token)) {
        throw "CSRF endpoint did not return a token."
    }

    $email = "t1-$([Guid]::NewGuid().ToString('N'))@example.com"
    $registerBody = @{ email = $email; password = "password123" } | ConvertTo-Json -Compress
    $registerResponse = Invoke-JsonPost -Path "/api/auth/register" -Body $registerBody -CsrfToken $sessionBody.csrf_token
    if (-not $registerResponse.IsSuccessStatusCode) {
        throw "Registration failed with HTTP $([int]$registerResponse.StatusCode)."
    }

    $authBody = $registerResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
    if (-not $authBody.authenticated -or [string]::IsNullOrWhiteSpace($authBody.user.email)) {
        throw "Registration did not authenticate the user."
    }

    $authJson = $authBody | ConvertTo-Json -Compress
    if ($authJson -match "password_hash|secret|user_id") {
        throw "Private account data leaked through the auth response."
    }

    $cookie = $cookieContainer.GetCookies($baseUrl) | ForEach-Object { "$($_.Name)=$($_.Value)" }
    $cookieHeader = $cookie -join "; "

    $withoutCsrf = [System.Net.WebSockets.ClientWebSocket]::new()
    $withoutCsrf.Options.SetRequestHeader("Cookie", $cookieHeader)
    try {
        $withoutCsrf.ConnectAsync(
            [Uri]"ws://127.0.0.1:4000/live-angular/websocket?vsn=2.0.0",
            [Threading.CancellationToken]::None
        ).GetAwaiter().GetResult()
        throw "Socket connection without CSRF token was accepted."
    }
    catch [System.Net.WebSockets.WebSocketException] {
        Write-Output "PASS unauthorized websocket without CSRF token is rejected"
    }
    finally {
        $withoutCsrf.Dispose()
    }

    $socket = New-DemoWebSocket -Cookie $cookieHeader -CsrfToken $sessionBody.csrf_token
    try {
        $join = @("1", "1", $topic, "phx_join", @{ protocol = 1; params = @{} }) |
            ConvertTo-Json -Compress -Depth 10
        Send-WebSocketText -Socket $socket -Text $join

        do {
            $joinMessage = Receive-WebSocketText -Socket $socket
            $joinFrame = $joinMessage | ConvertFrom-Json
        } while ($joinFrame[3] -ne "phx_reply")

        if ($joinFrame[4].status -ne "ok" -or $joinFrame[4].response.state.count -ne 0) {
            throw "Counter join did not return the initial public snapshot."
        }

        $unauthorizedJoin = @(
            "1", "3", "la:admin:t1-unauthorized", "phx_join",
            @{ protocol = 1; params = @{} }
        ) | ConvertTo-Json -Compress -Depth 10
        Send-WebSocketText -Socket $socket -Text $unauthorizedJoin

        do {
            $unauthorizedMessage = Receive-WebSocketText -Socket $socket
            $unauthorizedFrame = $unauthorizedMessage | ConvertFrom-Json
        } while ($unauthorizedFrame[1] -ne "3")

        if ($unauthorizedFrame[3] -ne "phx_reply" -or $unauthorizedFrame[4].status -ne "error") {
            throw "Unauthorized view join was accepted."
        }

        Write-Output "PASS unauthorized view join is rejected"

        $event = @(
            "1", "2", $topic, "la:event",
            @{ id = "t1-increment"; name = "increment"; payload = @{} }
        ) | ConvertTo-Json -Compress -Depth 10
        Send-WebSocketText -Socket $socket -Text $event

        $snapshotMessage = $null
        $replyMessage = $null
        while ($null -eq $snapshotMessage -or $null -eq $replyMessage) {
            $message = Receive-WebSocketText -Socket $socket
            $frame = $message | ConvertFrom-Json
            if ($frame[3] -eq "la:snapshot") { $snapshotMessage = $message }
            if ($frame[3] -eq "phx_reply") { $replyMessage = $message }
            if ($message -match "secret|user_id") {
                throw "Private state or trusted context appeared in a websocket frame."
            }
        }

        $snapshot = $snapshotMessage | ConvertFrom-Json
        $reply = $replyMessage | ConvertFrom-Json
        if ($snapshot[4].state.count -ne 1 -or $reply[4].response.id -ne "t1-increment") {
            throw "Counter event did not produce the expected snapshot and reply."
        }

        $malformedEvent = @(
            "1", "4", $topic, "la:event",
            @{ id = "t1-malformed"; name = "increment"; payload = @{ __proto__ = @{} } }
        ) | ConvertTo-Json -Compress -Depth 10
        Send-WebSocketText -Socket $socket -Text $malformedEvent

        do {
            $malformedMessage = Receive-WebSocketText -Socket $socket
            $malformedFrame = $malformedMessage | ConvertFrom-Json
        } while ($malformedFrame[1] -ne "4")

        if ($malformedFrame[3] -ne "phx_reply" -or $malformedFrame[4].status -ne "error") {
            throw "Malformed event payload was accepted."
        }

        Write-Output "PASS malformed event payload is rejected"

        Write-Output "PASS authenticated join, event reply and public snapshot"
        Write-Output "PASS private state and trusted context are absent from websocket frames"
    }
    finally {
        $socket.Dispose()
    }
}
finally {
    $http.Dispose()
}
