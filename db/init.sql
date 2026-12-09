CREATE SCHEMA doses;
CREATE TABLE doses.snapshots (player_id bigint PRIMARY KEY, value numeric NOT NULL CHECK (value >= 0));
CREATE SCHEMA commands;
CREATE TABLE commands.resets (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    player_id bigint NOT NULL,
    pending boolean NOT NULL DEFAULT true
);
CREATE UNIQUE INDEX one_pending_reset ON commands.resets(player_id) WHERE pending;
