/*
 * Vencord, a Discord client mod
 * Copyright (c) 2026 John99101
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import * as DataStore from "@api/DataStore";
import { definePluginSettings } from "@api/Settings";
import { Paragraph } from "@components/Paragraph";
import { Logger } from "@utils/Logger";
import definePlugin, { OptionType } from "@utils/types";
import { RunningGameStore } from "@webpack/common";

const STORE_KEY = "GameTime_times"; // { [game name]: milliseconds played }
const TICK_MS = 60_000;
// A longer gap means the PC was asleep, which must not count as playing.
const MAX_GAP_MS = 2 * TICK_MS;
const TOP_LIST_SIZE = 25;

const logger = new Logger("GameTime");
let times: Record<string, number> = {};
let lastTick = 0;
let timer: ReturnType<typeof setInterval> | undefined;

function formatTime(ms: number) {
    const minutes = Math.floor(ms / 60_000);
    const hours = Math.floor(minutes / 60);
    return hours ? `${hours} h ${minutes % 60} min` : `${minutes} min`;
}

async function tick() {
    const now = Date.now();
    const elapsed = now - lastTick;
    lastTick = now;
    if (elapsed > MAX_GAP_MS) return;

    // Launchers like Steam run in the background and are not playing.
    const games = new Set(RunningGameStore.getRunningGames().filter(game => !game.isLauncher && !game.hidden).map(game => game.name));
    if (!games.size) return;

    for (const name of games) times[name] = (times[name] ?? 0) + elapsed;
    await DataStore.set(STORE_KEY, times).catch(error => logger.error("Could not save play times", error));
}

function TopList() {
    const rows = Object.entries(times).sort((a, b) => b[1] - a[1]).slice(0, TOP_LIST_SIZE);
    if (!rows.length) return <Paragraph>No play time counted yet. Start a game Discord recognizes and it starts counting.</Paragraph>;
    return (
        <div>
            {rows.map(([name, ms], i) => <Paragraph key={name}>{i + 1}. {name}: {formatTime(ms)}</Paragraph>)}
        </div>
    );
}

const settings = definePluginSettings({
    topList: {
        type: OptionType.COMPONENT,
        component: TopList
    }
});

export default definePlugin({
    name: "GameTime",
    description: "Counts how long you play each game Discord detects, with a top list here",
    authors: [{ name: "John99101", id: 0n }],
    enabledByDefault: true,
    settings,

    async start() {
        times = await DataStore.get(STORE_KEY) ?? {};
        lastTick = Date.now();
        // Starts only after loading, so a save can never overwrite times that are not loaded yet.
        timer = setInterval(tick, TICK_MS);
    },

    stop() {
        clearInterval(timer);
        timer = undefined;
    }
});
