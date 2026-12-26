## Sunrise-Sunset

These rules cover `Chromahora/SunriseSunset/` and its tests in `ChromahoraTests/SunriseSunset/`.

- Build API dates and month keys from a Gregorian calendar in the store calendar's time zone, never the device calendar, which may be Buddhist or Japanese.
- Map each crossing by its fixed from → into phases and let `SolarDay.make` order them by time, never by field name, since a far `tz` can put evening crossings before morning ones.
- Read a day through `SolarDayRecord.solarDay(from:calendar:dayStart:dayEnd:)`, never from its own record alone, which lacks the evening before's crossings after midnight.
- Bump `SolarDayCache.formatVersion` whenever stored files stop reading correctly or lack days a month now holds, so they're fetched again.
- Keep the client's session without a `URLCache`, which even an ephemeral one has in memory. The disk cache is the only cache, and a copy could answer the debug drawer's cold reload, or a month fetched again for a day it lacked.
- Tests never touch the network: drive the provider through `StubSunriseSunsetFetcher`, and add real responses to `SunriseSunsetFixtures` fetched with `curl`, since Cloudflare rejects some clients' user agents.
