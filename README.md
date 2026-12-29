# CEWebS Services Base

Contracts (riddl) and code that is used by all services of CEWebS. Start your own service with the sample:

```sh
cewebs-servicesbase new hello    # scaffold the sample
hello/service start              # port 9030
cewebs-aman service aman hello   # the AMan in the directory aman offers the service
```

Change the port in `hello/service`, and the identifier, addresses and descriptions in `hello/service.xml`, before
the AMan is told about the service.

## Users

All services share the users in the `persons.xml`:

```xml
<persons limited="tutor lecturer">
  <person id="jane" firstname="Jane" lastname="Doe" email="" pass="" role="tutor" group="1" team="1"/>
</persons>
```

`role` is one arbitrary word, `false` for new users. `CEWebS::Person::role` tells what it means:

* `true` - may do everything: the role `admin` (and `true`, from older files)
* `limited` - may see reports: all roles in the attribute `limited` of `persons`, separated by spaces. If the
  attribute is missing, the role `limited`
* `false` - every other role

`CEWebS::Person::name` is the first name and last name. Older files with only one attribute `name`,
and `admin` instead of `role`, still work.

See the README of `cewebs-transformationengine` for how all parts of CEWebS work together.

## License

GPL-3.0-or-later, see LICENSE.GPL.
