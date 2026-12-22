# SendHQ MCP

Send transactional email from coding agents using the hosted SendHQ MCP server.

- Endpoint — `https://app.sendhq.app/mcp`
- Transport — stateless Streamable HTTP with JSON-RPC 2.0
- Authentication — `Authorization: Bearer <key>` on every request, including initialization

[SendHQ](https://sendhq.app/) · [API docs](https://sendhq.app/docs/) · [Dashboard](https://app.sendhq.app/dashboard/) · [Agent setup guide](https://sendhq.app/ai-agents/) · [Glama](https://glama.ai/mcp/connectors/app.sendhq/sendhq)

This repository contains connection examples and a discovery manifest for the hosted service. [mcp.json](mcp.json) describes the connector for this repository.

## Tools

| Tool | Scope | Use |
| --- | --- | --- |
| `send_email` | `send` | Queue email from a verified sending domain. Supply an inline body or a template ID and variables, plus an `idempotency_key`. |
| `get_email_status` | `read` | Inspect the status and event history of an email by ID. |
| `list_recent_emails` | `read` | List recently accepted emails, newest first. Optional `limit`, default 25 and maximum 100. |
| `list_templates` | `read` | List template IDs, names, and variable names. Pass `next_cursor` as `before` to get the next page. |
| `get_balance` | `read` | Check the account plan, usage, allowances, and subscription status. |
| `diagnose_domain` | `read` | Compare expected Amazon SES DKIM TXT and return-path MX/SPF records for an enrolled sending hostname with public DNS answers. Returns findings and suggested fixes without changing DNS. |

`tools/list` returns the tools allowed by your key. Directory listings can lag server releases. For the REST interface for receiving email, see the [SendHQ product guides](https://github.com/stanx2005/sendhq).

## Create a scoped key

1. Sign in to the [dashboard](https://app.sendhq.app/dashboard/) with a verified email. To send, add and verify a sending domain.
2. Open **Account → API keys → Create key**. Use a dedicated key for each client and store it privately.
3. Use `send` for sending or `read` for account and domain diagnostics. Grant both only if one workflow needs both.

Keep keys out of prompts and version control. Review the sender, recipient, and content before approving a real send. Use an inbox you control to try the example.

## Connect your client

Add SendHQ to your private client settings. Merge each JSON example into the existing configuration if you already use other servers.

### Claude Code

```sh
claude mcp add --transport http sendhq https://app.sendhq.app/mcp \
  --header "Authorization: Bearer ${SENDHQ_API_KEY:?Set SENDHQ_API_KEY first}"
```

Run `claude mcp list` or use `/mcp` to check the connection. The add command stores the header in your local Claude configuration.

### Cursor

Set `SENDHQ_API_KEY` in the environment that launches Cursor. Add this to your user configuration at `~/.cursor/mcp.json`, then reload the server.

```json
{
  "mcpServers": {
    "sendhq": {
      "url": "https://app.sendhq.app/mcp",
      "headers": { "Authorization": "Bearer ${env:SENDHQ_API_KEY}" }
    }
  }
}
```

### Codex CLI

Set `SENDHQ_API_KEY` in the environment that launches Codex. Add this to `~/.codex/config.toml`, then start a new session.

```toml
[mcp_servers.sendhq]
url = "https://app.sendhq.app/mcp"
bearer_token_env_var = "SENDHQ_API_KEY"
```

### Cline

Open **MCP Servers → Configure → Configure MCP Servers**, then replace the placeholder in this private configuration entry.

```json
{
  "mcpServers": {
    "sendhq": {
      "type": "streamableHttp",
      "url": "https://app.sendhq.app/mcp",
      "headers": { "Authorization": "Bearer YOUR_API_KEY" },
      "autoApprove": []
    }
  }
}
```

See the [agent setup guide](https://sendhq.app/ai-agents/) for Claude Desktop and VS Code.

## List your tools with cURL

Set `SENDHQ_API_KEY` privately in your shell. Confirm that the initialization result negotiates `2025-11-25` before running the last two calls. Use the negotiated revision if it differs.

```sh
mcp_post() {
  : "${SENDHQ_API_KEY:?Set SENDHQ_API_KEY first}"
  printf 'Authorization: Bearer %s\n' "$SENDHQ_API_KEY" |
    curl -q --silent --show-error --fail-with-body 'https://app.sendhq.app/mcp' \
      --header @- --header 'Content-Type: application/json' \
      --header 'Accept: application/json, text/event-stream' "$@"
}

mcp_post --data-binary '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"curl","version":"1.0"}}}'

mcp_post --header 'MCP-Protocol-Version: 2025-11-25' \
  --data-binary '{"jsonrpc":"2.0","method":"notifications/initialized"}'

mcp_post --header 'MCP-Protocol-Version: 2025-11-25' \
  --data-binary '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'
```

Initialization and discovery do not send email. Notifications return an empty HTTP `202`. Use [examples/send-email.sh](examples/send-email.sh) to try a send. A receipt confirms acceptance for processing. Reuse the original idempotency key and unchanged payload if you retry within 24 hours.

## Pricing

Trial is $0 for seven days, up to 2,000 emails per UTC day, with no card. Pro is $7/month for 25,000 emails and Scale is $20/month for 100,000 emails per UTC month. Paid tiers charge $0.50 per started 1,000 extra sends. Volume pricing is by quote. See [current pricing](https://sendhq.app/pricing/).

## Related repositories

[Product and guides](https://github.com/stanx2005/sendhq) · [Node SDK](https://github.com/stanx2005/sendhq-sdk-node) · [CLI](https://github.com/stanx2005/sendhq-cli) · [Python SDK](https://github.com/stanx2005/sendhq-sdk-python) · [PHP SDK](https://github.com/stanx2005/sendhq-sdk-php)

## License

The files in this repository are licensed under [MIT](LICENSE). The hosted SendHQ service is closed-source.
