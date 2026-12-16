import test from "node:test";
import assert from "node:assert/strict";
import { parseObsidianPluginCallback } from "../lib.mjs";

const CHAT = "-1004381160173";
const ALLOW = "123456";

test("ignores non-obsidian callbacks and ordinary messages", () => {
  assert.equal(parseObsidianPluginCallback({ message: { text: "hello" } }, CHAT, ALLOW).status, "ignore");
  assert.equal(
    parseObsidianPluginCallback(
      { callback_query: { id: "1", from: { id: 123456 }, data: "1", message: { chat: { id: -1004381160173 }, message_id: 9 } } },
      CHAT,
      ALLOW
    ).status,
    "ignore"
  );
});

test("rejects unauthorized chat, bot sender, or disallowed user", () => {
  const wrongChat = {
    callback_query: { id: "2", from: { id: 123456 }, data: "op:a:C:m:watchdeck", message: { chat: { id: -999 }, message_id: 9 } },
  };
  assert.equal(parseObsidianPluginCallback(wrongChat, CHAT, ALLOW).status, "unauthorized");

  const wrongUser = {
    callback_query: { id: "3", from: { id: 999999 }, data: "op:a:C:m:watchdeck", message: { chat: { id: -1004381160173 }, message_id: 9 } },
  };
  assert.equal(parseObsidianPluginCallback(wrongUser, CHAT, ALLOW).status, "unauthorized");

  const botSender = {
    callback_query: { id: "4", from: { id: 123456, is_bot: true }, data: "op:a:C:m:watchdeck", message: { chat: { id: -1004381160173 }, message_id: 9 } },
  };
  assert.equal(parseObsidianPluginCallback(botSender, CHAT, ALLOW).status, "unauthorized");

  const emptyAllowList = {
    callback_query: { id: "4b", from: { id: 123456 }, data: "op:a:C:m:watchdeck", message: { chat: { id: -1004381160173 }, message_id: 9 } },
  };
  assert.equal(parseObsidianPluginCallback(emptyAllowList, CHAT, "").status, "unauthorized");
});

test("rejects malformed or path-traversal op: payloads", () => {
  for (const bad of [
    "op:x:C:m:foo",
    "op:a:Z:m:foo",
    "op:a:C:z:foo",
    "op:a:C:m:../etc/passwd",
    "op:a:C:m:foo;rm -rf /",
    "op:a:C:m:foo..bar",
    "op:a:t:m:nothex!",
  ]) {
    const upd = {
      callback_query: { id: "5", from: { id: 123456 }, data: bad, message: { chat: { id: -1004381160173 }, message_id: 9 } },
    };
    assert.equal(parseObsidianPluginCallback(upd, CHAT, ALLOW).status, "invalid", `expected invalid for ${bad}`);
  }
});

test("accepts valid direct and token payloads", () => {
  for (const good of ["op:a:C:m:obsidian-linter", "op:o:H:b:watchdeck", "op:d:X:m:postbox", "op:a:t:b:0123456789"]) {
    const upd = {
      callback_query: { id: "6", from: { id: 123456 }, data: good, message: { chat: { id: -1004381160173 }, message_id: 42 } },
    };
    const res = parseObsidianPluginCallback(upd, CHAT, ALLOW);
    assert.equal(res.status, "ok", `expected ok for ${good}`);
    assert.equal(res.data, good);
    assert.equal(res.messageId, 42);
    assert.equal(res.callbackId, "6");
  }
});
