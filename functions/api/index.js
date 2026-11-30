// Vercel entry: every /api/* request is served by the Express app.
// waitUntil keeps memory extraction running after the reply is sent.
const { waitUntil } = require("@vercel/functions");
const { createApp } = require("../lib/server/app");

module.exports = createApp(waitUntil);
