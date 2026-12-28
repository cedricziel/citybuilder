## ADDED Requirements

### Requirement: The game never halts the engine between a node's check and its start

Every pause and stop of the engine by the game SHALL run on the queue that starts player nodes, after the calls made before it, so none falls between a node's check of its engine and its `play()`. The caller MUST NOT wait for the queue. A start of the engine SHALL drop a pause or stop that has not yet run. A node SHALL NOT be started while its engine does not run.

#### Scenario: A stop waits for the calls before it

- **WHEN** a node's start waits on the queue and the game pauses or stops the engine
- **THEN** the caller returns at once, the node starts on the running engine, and then the engine halts

#### Scenario: A node asked to play after a stop is not started

- **WHEN** a node is asked to play after the game paused or stopped the engine
- **THEN** it is not started

#### Scenario: A start overtakes a stop

- **WHEN** the game starts the engine again before a pause or stop has had its turn
- **THEN** the engine keeps running
