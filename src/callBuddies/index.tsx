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
import type { User } from "@vencord/discord-types";
import { Menu, SelectedChannelStore, UsernameUtils, UserStore, VoiceStateStore } from "@webpack/common";

const STORE_KEY = "CallBuddies_times"; // { [userId]: milliseconds in the same call }
const TICK_MS = 60_000;
// A longer gap means the PC was asleep, which must not count as time together.
const MAX_GAP_MS = 2 * TICK_MS;
const TOP_LIST_SIZE = 25;

const logger = new Logger("CallBuddies");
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
    const channelId = SelectedChannelStore.getVoiceChannelId();
    if (elapsed > MAX_GAP_MS || !channelId) return;

    const myId = UserStore.getCurrentUser().id;
    const others = Object.keys(VoiceStateStore.getVoiceStatesForChannel(channelId) ?? {})
        .filter(id => id !== myId && !UserStore.getUser(id)?.bot);
    if (!others.length) return;

    for (const id of others) times[id] = (times[id] ?? 0) + elapsed;
    await DataStore.set(STORE_KEY, times).catch(error => logger.error("Could not save call times", error));
}

function TopList() {
    const rows = Object.entries(times).sort((a, b) => b[1] - a[1]).slice(0, TOP_LIST_SIZE);
    if (!rows.length) return <Paragraph>No call time counted yet. Join a call with someone and it starts counting.</Paragraph>;
    return (
        <div>
            {rows.map(([id, ms], i) => {
                const user = UserStore.getUser(id);
                return <Paragraph key={id}>{i + 1}. {user ? UsernameUtils.getName(user) : `Unknown user (${id})`}: {formatTime(ms)}</Paragraph>;
            })}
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
    name: "CallBuddies",
    description: "Counts how long you have been in calls with each person. Right-click someone to see it, or see your top list here",
    authors: [{ name: "John99101", id: 0n }],
    enabledByDefault: true,
    settings,

    contextMenus: {
        "user-context"(children, props?: { user?: User; }) {
            const ms = props?.user && times[props.user.id];
            if (!ms) return;
            children.push(
                <Menu.MenuGroup key="vc-call-buddies">
                    <Menu.MenuItem id="vc-call-buddies-time" label={`In calls together: ${formatTime(ms)}`} disabled />
                </Menu.MenuGroup>
            );
        }
    },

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
