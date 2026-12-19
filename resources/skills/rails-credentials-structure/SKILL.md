---
name: rails-credentials-structure
description: "List the keys in encrypted Rails credentials without printing a single secret value. Use whenever you need to know which keys exist in config/credentials for any environment, for example to wire a credentials.dig(...) lookup, instead of running a bare credentials:show."
---

# Rails credentials: keys only

`rails credentials:show` prints every secret into the transcript and the logs. Pipe it through a filter that keeps the key names and drops the values. Run it from the app root, with the environment's key available:

```bash
bin/rails credentials:show --environment production | awk 'BEGIN{FS=":"}{printf "%s:\n", $1}' | sed '/^:$/d'
```

- Use `--environment development` or `staging` for those files, or drop the flag for `config/credentials.yml.enc`.
- Indentation survives, so nested keys read as a tree.
- In a direnv project, prefix it with `direnv exec .`.
- If BSD `awk` or `sed` misbehaves, use `gawk` and `gsed`.
