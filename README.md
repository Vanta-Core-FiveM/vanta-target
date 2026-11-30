# vanta-target

Look-and-interact targeting for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Hold the target key
(Left Alt by default), look at a person, vehicle, object or zone, and pick an option. Forked from qb-target.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core)

That's all: **PolyZone is not needed**. Circle, box, polygon, entity and combo zones are built in
([zones.lua](zones.lua)) with the same options and shapes PolyZone used, so existing zone definitions line up exactly.

## Installation

Put this folder in your `resources` directory and add, after `vanta-core`:

```cfg
ensure vanta-target
```

## Usage

```lua
exports['vanta-target']:AddBoxZone('cityhall-desk', vector3(-551.0, -191.2, 38.2), 1.5, 1.0, {
    name = 'cityhall-desk', heading = 30.0, minZ = 37.2, maxZ = 39.2,
}, {
    options = {
        { type = 'client', event = 'cityhall:client:open', icon = 'fas fa-id-card', label = 'Open City Hall' },
    },
    distance = 2.0,
})
```

Option `type` can be `client`, `server`, `command` or `vantacommand` (a command registered with Vanta Core;
`qbcommand` also works). Options can require a job, job type, gang, citizen id or item. Item checks use the
inventory set in Vanta Core's `Config.Integrations.Inventory`; without one running, item-gated options are hidden.

See [TEMPLATES.md](TEMPLATES.md) for every export and option, and [EXAMPLES.md](EXAMPLES.md) for examples.

## QBCore compatibility

The resource also answers to `qb-target`: `exports['qb-target']:...` calls and `dependency 'qb-target'` work
unchanged. Zones that other resources pass to `AddComboZone`, including PolyZone zones, are rebuilt from their data.

## Credits

Based on qb-target by BerkieB and the QBCore Framework contributors, which builds on
[qtarget](https://github.com/overextended/qtarget), [bt-target](https://github.com/brentN5/bt-target) and
[ms-peds](https://github.com/MiddleSkillz/ms-peds). Their history is kept in this repository's git log.

## License

GPL-3.0, see [LICENSE](LICENSE).
