# JSON → TypeScript / Zod / Valibot — GitHub Action

Convert a JSON sample into a **TypeScript interface**, **Zod schema**, or **Valibot schema** inside any GitHub Actions workflow. Either capture the result as a step output, or write it straight into your repo so a later step can commit the regenerated types.

This action is a thin wrapper around the public [json-to-ts](https://json-to-ts-app.netlify.app/) HTTP API. Same algorithm as the hosted converter — three artifacts (UI, HTTP API, this Action), one parity contract.

[![Live demo](https://img.shields.io/badge/demo-live-brightgreen.svg)](https://json-to-ts-app.netlify.app/)
[![HTTP API](https://img.shields.io/badge/HTTP%20API-/api/convert-78dce8.svg)](https://json-to-ts-app.netlify.app/api/)
[![MIT License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

## Quickstart

```yaml
- uses: SolvoHQ/json-to-ts-action@v1
  id: types
  with:
    json: '{"id": 42, "email": "ada@example.com"}'
    mode: ts                       # ts | zod | valibot
    root: User                     # name of the generated type / schema
    output-path: src/types/user.ts # optional — write to a file
```

## Inputs

| name          | required | default                                          | description |
|---------------|----------|--------------------------------------------------|-------------|
| `json`        | yes      | —                                                | JSON sample to convert (string). |
| `mode`        | no       | `ts`                                             | One of `ts`, `zod`, `valibot`. |
| `root`        | no       | `Root`                                           | Name of the root type / schema. |
| `type`        | no       | `false`                                          | `ts` mode only — emit `type` alias instead of `interface`. |
| `output-path` | no       | (unset)                                          | If set, the generated code is written to this path inside the workspace. If unset, it is exposed as the `code` step output. |
| `api-url`     | no       | `https://json-to-ts-app.netlify.app/api/convert` | Override the API endpoint. |

## Outputs

| name   | description |
|--------|-------------|
| `code` | Generated code. Populated only when `output-path` is unset. |

## Usage examples

### 1. TypeScript interface, written to a file

```yaml
- uses: actions/checkout@v4

- uses: SolvoHQ/json-to-ts-action@v1
  with:
    json: ${{ steps.fetch_sample.outputs.body }}
    mode: ts
    root: ApiResponse
    output-path: src/generated/api-response.ts
```

### 2. Zod schema, captured as a step output

```yaml
- uses: SolvoHQ/json-to-ts-action@v1
  id: schema
  with:
    json: '{"event":"checkout.session.completed","data":{"object":{"id":"cs_test_123"}}}'
    mode: zod
    root: StripeEvent

- name: Print the generated schema
  run: echo "${{ steps.schema.outputs.code }}"
```

### 3. Valibot schema, regenerated and committed back to the repo

```yaml
- uses: actions/checkout@v4

- uses: SolvoHQ/json-to-ts-action@v1
  with:
    json: ${{ secrets.SAMPLE_PAYLOAD }}
    mode: valibot
    root: WebhookPayload
    output-path: src/schemas/webhook.valibot.ts

- run: |
    git config user.name 'github-actions[bot]'
    git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
    git add src/schemas/webhook.valibot.ts
    git diff --cached --quiet || (
      git commit -m 'chore: regenerate webhook schema'
      git push
    )
```

## How it works

This is a **composite (bash) action**. It does one thing:

1. POSTs your `json` input to `https://json-to-ts-app.netlify.app/api/convert`.
2. Either writes the response to `output-path`, or exposes it as the `code` step output.

No Node setup, no Docker image, no bundled emitter — just `curl` and `jq`, both preinstalled on every GitHub-hosted runner. Cold start ≈ 1 second.

If the API is unreachable or returns a non-200, the step fails loudly with a `::error::` annotation. Empty output is also treated as an error.

### Why curl-the-API instead of bundling the emitter?

So upgrades to the converter (new JSON shapes, smarter unions, edge-case fixes) flow into your CI workflow automatically — no `@v2` bump needed. The hosted [json-to-ts API](https://json-to-ts-app.netlify.app/api/) is the single source of truth for the conversion algorithm. The hosted UI, the npm CLI, and this Action are three parity-checked clients of one emitter.

## See also

- **Hosted UI** — paste JSON, get TS / Zod / Valibot, copy out: <https://json-to-ts-app.netlify.app/>
- **HTTP API docs** — <https://json-to-ts-app.netlify.app/api/>
- **Source repo (monorepo)** — [SolvoHQ/json-to-ts](https://github.com/SolvoHQ/json-to-ts)

## License

[MIT](LICENSE)
