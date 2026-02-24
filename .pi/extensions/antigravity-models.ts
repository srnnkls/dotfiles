import type { ExtensionAPI } from "@mariozechner/pi-coding-agent";
import { antigravityOAuthProvider } from "@mariozechner/pi-ai";

export default function (pi: ExtensionAPI) {
  pi.registerProvider("google-antigravity", {
    baseUrl: "https://daily-cloudcode-pa.sandbox.googleapis.com",
    api: "google-gemini-cli",
    oauth: antigravityOAuthProvider,
    models: [
      {
        id: "claude-opus-4-5-thinking",
        name: "Claude Opus 4.5 Thinking (Antigravity)",
        reasoning: true,
        input: ["text", "image"],
        cost: { input: 5, output: 25, cacheRead: 0.5, cacheWrite: 6.25 },
        contextWindow: 200000,
        maxTokens: 64000,
      },
      {
        id: "claude-opus-4-6-thinking",
        name: "Claude Opus 4.6 Thinking (Antigravity)",
        reasoning: true,
        input: ["text", "image"],
        cost: { input: 5, output: 25, cacheRead: 0.5, cacheWrite: 6.25 },
        contextWindow: 200000,
        maxTokens: 128000,
      },
      {
        id: "claude-sonnet-4-5",
        name: "Claude Sonnet 4.5 (Antigravity)",
        reasoning: false,
        input: ["text", "image"],
        cost: { input: 3, output: 15, cacheRead: 0.3, cacheWrite: 3.75 },
        contextWindow: 200000,
        maxTokens: 64000,
      },
      {
        id: "claude-sonnet-4-5-thinking",
        name: "Claude Sonnet 4.5 Thinking (Antigravity)",
        reasoning: true,
        input: ["text", "image"],
        cost: { input: 3, output: 15, cacheRead: 0.3, cacheWrite: 3.75 },
        contextWindow: 200000,
        maxTokens: 64000,
      },
      {
        id: "gemini-3-flash",
        name: "Gemini 3 Flash (Antigravity)",
        reasoning: true,
        input: ["text", "image"],
        cost: { input: 0.5, output: 3, cacheRead: 0.5, cacheWrite: 0 },
        contextWindow: 1048576,
        maxTokens: 65535,
      },
      {
        id: "gemini-3-pro-high",
        name: "Gemini 3 Pro High (Antigravity)",
        reasoning: true,
        input: ["text", "image"],
        cost: { input: 2, output: 12, cacheRead: 0.2, cacheWrite: 2.375 },
        contextWindow: 1048576,
        maxTokens: 65535,
      },
      {
        id: "gemini-3-pro-low",
        name: "Gemini 3 Pro Low (Antigravity)",
        reasoning: true,
        input: ["text", "image"],
        cost: { input: 2, output: 12, cacheRead: 0.2, cacheWrite: 2.375 },
        contextWindow: 1048576,
        maxTokens: 65535,
      },
      {
        id: "gpt-oss-120b-medium",
        name: "GPT-OSS 120B Medium (Antigravity)",
        reasoning: false,
        input: ["text"],
        cost: { input: 0.09, output: 0.36, cacheRead: 0, cacheWrite: 0 },
        contextWindow: 131072,
        maxTokens: 32768,
      },
    ],
  });
}
