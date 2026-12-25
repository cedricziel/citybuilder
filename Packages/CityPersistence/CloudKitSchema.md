# CloudKit schema

Container: `iCloud.com.cedricziel.citybuilder`. Database: private. Zone: the default private zone.

## Record type `CitySave`

The client keeps one record for each game. The record name is the game ID as an uppercase UUID string, so a second upload for a game replaces the first record. Deleting a town doesn't delete its record: it becomes a marker, so that another device doesn't upload the town again.

| Field           | Type   | Notes                                                     |
| --------------- | ------ | --------------------------------------------------------- |
| `gameID`        | String | The game ID as a UUID string. It matches the record name. |
| `body`          | Asset  | The encoded save file. A deletion marker has none.        |
| `currentDevice` | String | The device that uploaded the record last.                 |
| `name`          | String | The player's name for the town. Empty without one.        |
| `renamedAt`     | Date   | When the player last renamed the town. The later wins.    |
| `defaultName`   | String | The name the town has without one of the player's.        |
| `origin`        | String | `freePlay`, `scenario:<id>` or `chapter:<id>`.            |
| `deletedAt`     | Date   | When the town was deleted. Set only on a marker.          |

A record saved before `name`, `renamedAt`, `defaultName` and `origin` were added has none of them. The next launch of a device that holds the town adds them.

The client reads the modification date from the record's system field. The record type has no field of its own for it.

## Indexes

| Field        | Index     | Why                                                                                                                   |
| ------------ | --------- | --------------------------------------------------------------------------------------------------------------------- |
| `recordName` | Queryable | `listGames()` queries every `CitySave` record. CloudKit refuses a query on a record type that has no queryable index. |

## Deploying

1. In development, the first upload creates the record type. You can also create it by hand in the CloudKit console.
2. In the console, add the `recordName` queryable index to `CitySave`.
3. Deploy the schema to production. TestFlight and App Store builds use the production environment and cannot sync until this step is done.
