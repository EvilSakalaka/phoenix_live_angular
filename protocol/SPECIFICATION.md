# Wire protocol v1


Use native Phoenix join, leave, reply and heartbeat rather than duplicating transport messages. Topic `la:<view_key>:<instance_id>`; validate lengths, syntax and authorization. Join payload: `{protocol:1, params:{}}`. Join success: `{protocol:1, epoch:"opaque-server-id", version:0, state:{count:0}}`. Each new mount generates a fresh epoch. Reject unsupported protocol versions explicitly.

Client event `la:event`: `{id:"unique-request-id", name:"increment", payload:{}}`. Reply via native Phoenix push reply: `{id, epoch, version, result:{}}` or sanitized error `{code,message}`. Reply version identifies committed state; promise success does not imply patch has already been applied. Do not automatically replay mutations after timeout/disconnect; report outcome unknown. Application-level idempotency is needed for durable operations.

Server event `la:patch` (v0.2): `{epoch, base:0, version:1, set:{count:1}, unset:[]}`. Top-level replacement only; nested objects and arrays are replaced wholesale. Distinguish null from deletion. Apply atomically if epoch and base match; ignore stale duplicates; resync on gaps. No-op changes do not increment version. MVP uses `la:snapshot` instead of patches, with full public state and monotonically increasing version. Server-driven changes from handle_info use the same path. Server event `la:effect`: `{name,payload}` for non-state notifications, not durable delivery. `la:resync` requests a fresh snapshot through a native reply. Reject invalid message shapes, overlapping set/unset keys and unsafe object keys. Never merge untrusted objects into prototypes.



## MVP clarifications
Native Phoenix join/leave; no custom mount/unmount messages. Initial version 0; each new join epoch is unique. `la:snapshot` and resync reply carry `{protocol:1, epoch, version, state}`. Apply same-epoch snapshots only if version is not older; new epoch accepted only from successful join. `la:patch` and `la:effect` deferred in v0.1. Event payload must be a JSON object; error replies use stable sanitized codes. Request IDs correlate replies, not a deduplication guarantee. Suggested codes: unauthorized, invalid_payload, unknown_view, unknown_event, unsupported_protocol, rate_limited, internal_error. Document exact configured limits in host. No automatic mutation replay. Protocol changes require shared fixtures and tests.
