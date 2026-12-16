# SendHQ MCP

[![SendHQ MCP connector – tool definition quality and endpoint health on Glama](https://glama.ai/mcp/connectors/app.sendhq.app/send-hq/badges/score.svg)](https://glama.ai/mcp/connectors/app.sendhq.app/send-hq)

<video src="demo.mp4" controls muted width="100%"></video>

Send transactional email from coding agents using the hosted SendHQ MCP server.

- **Endpoint** — `https://app.sendhq.app/mcp`
- **Transport** — stateless Streamable HTTP, JSON-RPC 2.0 over POST
- **Authentication** — `Authorization: Bearer YOUR_API_KEY` on every request, including `initialize`
- [API documentation](https://sendhq.app/docs/) · [MCP setup guide](https://sendhq.app/ai-agents/) · [Dashboard](https://app.sendhq.app/dashboard/) · [SendHQ](https://sendhq.app/)

This repository contains connection examples for the hosted service. There is no local server to install. [mcp.json](mcp.json) is discovery metadata for this repository, not an official MCP Registry `server.json` or a directory submission.

## Tools

| Tool | Required scope | Description |
| --- | --- | --- |
| `send_email` | `send` | Queue a real email from a verified domain for delivery. Supply text/html or template_id with variables. Reuse the same idempotency_key and payload for retries within 24 hours. Suppressed recipients get a failed email receipt and consume no send allowance. |
| `get_email_status` | `read` | Read an email, including its current status and full event history. |
| `list_recent_emails` | `read` | List the most recently accepted emails first. Default 25, maximum 100. |
| `list_templates` | `read` | List template IDs, names and required variable names. Pass next_cursor as before for the next page. |
| `get_balance` | `read` | Get your plan, trial end, current daily and monthly usage, allowances and subscription status. |

## Create a scoped key

1. Sign in to the [dashboard](https://app.sendhq.app/dashboard/) with a verified email. For sending, add and verify a sending domain.
2. Open **Account → API keys → Create key**. Make a dedicated key for each client and store it privately when it is shown.
3. Select only `send` for an agent that sends mail. Use only `read` for monitoring. Add `read` to an agent's key only if it also needs status, history, template discovery, or balance. The `webhooks:manage` and `keys:manage` scopes are not needed for MCP.

`tools/list` returns only the tools allowed by the supplied key. A send-only key still permits real sends from your account's verified domains. Use a mailbox you control for testing. Keep real keys out of prompts, screenshots, and version control.

## Connect your client

Replace `YOUR_API_KEY` only in your local configuration. Merge each JSON example into your existing `mcpServers` map if you already use other servers. If your client configuration lives under a project directory, keep any file containing a real key out of Git.

### Claude Code

Terminal:

```sh
claude mcp add --transport http sendhq https://app.sendhq.app/mcp \
  --header "Authorization: Bearer YOUR_API_KEY"
```

### Cline

`cline_mcp_settings.json`:

```json
{
  "mcpServers": {
    "sendhq": {
      "type": "streamableHttp",
      "url": "https://app.sendhq.app/mcp",
      "headers": {
        "Authorization": "Bearer YOUR_API_KEY"
      }
    }
  }
}
```

### Cursor

`.cursor/mcp.json`:

```json
{
  "mcpServers": {
    "sendhq": {
      "url": "https://app.sendhq.app/mcp",
      "headers": {
        "Authorization": "Bearer YOUR_API_KEY"
      }
    }
  }
}
```

### Codex CLI

`~/.codex/config.toml`:

```toml
[mcp_servers.sendhq]
url = "https://app.sendhq.app/mcp"
http_headers = { "Authorization" = "Bearer YOUR_API_KEY" }
```

## List your tools with cURL

Set `SENDHQ_API_KEY` privately in your shell before running this example. Initialize first and check that the response confirms protocol `2025-11-25`. Then send the notification and list the tools your key can access. These calls do not send email.

```sh
mcp_post() {
  curl --silent --show-error --fail-with-body https://app.sendhq.app/mcp \
    -H "Authorization: Bearer ${SENDHQ_API_KEY:?Set SENDHQ_API_KEY first}" \
    -H 'Content-Type: application/json' \
    -H 'Accept: application/json, text/event-stream' "$@"
}

mcp_post --data-binary '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"curl","version":"1.0"}}}'

mcp_post -H 'MCP-Protocol-Version: 2025-11-25' \
  --data-binary '{"jsonrpc":"2.0","method":"notifications/initialized"}'

mcp_post -H 'MCP-Protocol-Version: 2025-11-25' \
  --data-binary '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'
```

The server returns JSON, issues no session ID, and returns HTTP `202` with no body for the accepted notification. Use the negotiated `MCP-Protocol-Version` on every subsequent request. See [examples/send-email.sh](examples/send-email.sh) to call `send_email` from a verified domain. A send receipt is not proof of delivery.

## Why SendHQ

- **Idempotent retries.** Reuse the same `idempotency_key` and unchanged payload within 24 hours to recover the original send receipt. A different payload conflicts, and after the window expires the same key can send again.
- **Templates with variables.** Give the agent a known `template_id` and its variables, or provide the email body directly. A read-only key can discover template IDs and variable names without seeing template bodies.
- **One-click Cloudflare DNS publishing.** For a sending domain that exactly matches the Cloudflare zone, the dashboard can publish required DNS records using a token scoped to that zone. DNS publication does not replace verification. Manual DNS setup is also available.
- **Suppression and bounce protection.** A permanent bounce or complaint adds the recipient to the account's suppression list. A suppressed recipient is not sent another message and does not consume send allowance. An account-level bounce shield can pause new sends.
- **Amazon SES delivery.** SendHQ operates its own Amazon SES account for SES delivery. You verify your domain in SendHQ and do not need an AWS account.

## Pricing

- **Free trial** — seven days, up to 2,000 emails per UTC day, no card required.
- **Pro** — $7 USD per month for 25,000 emails per UTC calendar month.
- **Send packs** — $5 USD for 1,000 additional sends, only for active subscribers when packs are enabled in the dashboard.

See [pricing and checkout availability](https://sendhq.app/pricing/) before upgrading.

## License

The files in this repository are licensed under [MIT](LICENSE).
