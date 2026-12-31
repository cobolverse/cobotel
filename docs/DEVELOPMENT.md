# Development

Follow [the build and link example](../README.md). The native adapter uses Linux getrandom, POSIX clock and file operations and libcurl with asynchronous DNS. GNU C17 is used for the code emitted by GnuCOBOL 3.2 because its generated prototypes predate C23. Run make setup before make validate.

## Clean consumer

With [cobpkg](https://github.com/cobolverse/cobpkg) and Python 3.11+, verify the current committed revision from an empty cache.

~~~sh
make build
export COB_CFLAGS='-pipe -std=gnu17'
COBPKG=/absolute/path/to/cobpkg.py bash tests/integration/package.sh
~~~

For your own application, place the exact audited 40-character commit in the dependency's rev field. Commit the resulting lockfile. Run cobpkg fetch --locked to recreate .cobpkg/include, then use COPY OTELREC OF COBOTEL and the same archive revision with -I .cobpkg/include. cobpkg provides copybooks and the portable validator. The explicit static link supplies the coordinator, Linux bindings and libcurl.

## Fixture maintenance

Run make build before python3 tests/browser/record.py. When changing the producing SDK, set the producer revision to the matching commit before capture. Review all synthetic exports in site/sessions.json and verify with the isolated backend check. Use make site-check to reproduce all six examples, compare normalized output and check the asset allowlist and vendored SHA-256 digests. The Pages workflow publishes build/pages only on main.
