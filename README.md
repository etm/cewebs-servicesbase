# CEWebS Services Base

Contracts (riddl) and code that is used by all services of CEWebS. Start your own service with the sample:

```sh
cewebs-servicesbase new hello    # scaffold the sample
hello/service start              # port 9030
cewebs-aman service aman hello   # the AMan in the directory aman offers the service
```

Change the port in `hello/service`, and the identifier, addresses and descriptions in `hello/service.xml`, before
the AMan is told about the service.

See the README of `cewebs-transformationengine` for how all parts of CEWebS work together.

## License

GPL-3.0-or-later, see LICENSE.GPL.
