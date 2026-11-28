# Pushing LFS blobs to BlissOS/vendor_gapps

Large proprietary files are tracked with Git LFS (see `.gitattributes`).
GitHub LFS quotas and timeouts are easier when **each large blob is its own commit**
and you push **one commit at a time**:

```bash
git push origin cinnamonbun
# wait for success, then create/push the next blob commit
```

If a push fails mid-LFS upload, fix/retry that single commit before adding more
blobs. Do not squash LFS blob commits after they have been pushed.
