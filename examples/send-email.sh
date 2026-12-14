#!/usr/bin/env bash
set -euo pipefail

# Requires Bash and curl 7.76+. This queues a real email to the address you supply.
# Set SENDHQ_API_KEY to a key with the send scope. Use your verified sender and
# an inbox you control. Reuse the command's third argument and the same addresses
# to retry this exact message within 24 hours without creating a duplicate.
if [[ $# != 3 ]]; then
  printf 'Usage: %s FROM TO IDEMPOTENCY_KEY\n' "$0" >&2
  exit 2
fi

: "${SENDHQ_API_KEY:?Set SENDHQ_API_KEY to a SendHQ key with the send scope}"
from=$1               # Mailbox on your verified SendHQ sending domain.
to=$2                 # The recipient mailbox for this test.
idempotency_key=$3    # A stable identifier for this logical send, e.g. receipt-order-123.
export LC_ALL=C
# Deliberately restrict these inputs so they can be interpolated into JSON
# without quotes, backslashes, or control characters. The API validates them further.
mailbox_pattern='^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z0-9-]+$'
key_pattern='^[A-Za-z0-9._-]{1,255}$'
bearer_pattern='^[-A-Za-z0-9._~+/]+=*$'
if [[ ! $from =~ $mailbox_pattern || ! $to =~ $mailbox_pattern ||
      ! $idempotency_key =~ $key_pattern || ! $SENDHQ_API_KEY =~ $bearer_pattern ]]; then
  printf 'Use plain mailbox addresses, a valid Bearer key, and 1–255 letters, digits, dots, underscores, or hyphens for the idempotency key.\n' >&2
  exit 2
fi

rpc() {
  # Supply the Authorization header on stdin rather than in curl's command line.
  printf 'Authorization: Bearer %s\n' "$SENDHQ_API_KEY" |
    curl -q --silent --show-error --fail-with-body --connect-timeout 10 --max-time 30 \
      --header @- --header 'Content-Type: application/json' \
      --header 'Accept: application/json, text/event-stream' \
      "$@" https://app.sendhq.app/mcp
}

# JSON-RPC 2.0 id correlates the response. The server negotiates the requested
# MCP protocol version. capabilities is empty because this client exposes none.
version=2025-11-25
init='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"sendhq-curl-example","version":"1.0.0"}}}'
protocol_pattern='"protocolVersion"[[:space:]]*:[[:space:]]*"2025-11-25"'
server_pattern='"name"[[:space:]]*:[[:space:]]*"sendhq"'
result_pattern='"result"[[:space:]]*:[[:space:]]*\{'
if ! response=$(rpc --data-binary "$init"); then
  printf 'Initialize request failed.\n%s\n' "$response" >&2
  exit 1
fi
if [[ ! $response =~ $result_pattern || ! $response =~ $protocol_pattern || ! $response =~ $server_pattern ]]; then
  printf 'Unexpected initialize response.\n%s\n' "$response" >&2
  exit 1
fi

# Confirm initialization with a notification (no JSON-RPC id; HTTP 202).
version_header="MCP-Protocol-Version: $version"
rpc --header "$version_header" \
  --data-binary '{"jsonrpc":"2.0","method":"notifications/initialized"}' >/dev/null

# tools/call names the tool. Its arguments include one sender, one recipient,
# a subject, a plain-text body, and the stable idempotency key for retries.
printf -v payload '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"send_email","arguments":{"from":"%s","to":"%s","subject":"SendHQ MCP example","text":"Test email sent with SendHQ MCP.","idempotency_key":"%s"}}}' \
  "$from" "$to" "$idempotency_key"
if ! response=$(rpc --header "$version_header" --data-binary "$payload"); then
  printf 'Send request failed. For an uncertain outcome, retry with the same key and payload.\n%s\n' "$response" >&2
  exit 1
fi

# A tool can fail under HTTP 200. Successful results contain an email receipt,
# not delivery confirmation. A suppressed recipient can yield a failed receipt.
tool_error_pattern='"isError"[[:space:]]*:[[:space:]]*true'
failed_receipt_pattern='\\"status\\"[[:space:]]*:[[:space:]]*\\"failed\\"'
if [[ ! $response =~ $result_pattern || $response =~ $tool_error_pattern || $response =~ $failed_receipt_pattern ]]; then
  printf 'Send tool failed or did not queue a message.\n%s\n' "$response" >&2
  exit 1
fi
printf '%s\n' "$response"
