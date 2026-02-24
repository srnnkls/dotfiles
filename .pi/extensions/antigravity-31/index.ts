import type { ExtensionAPI, Model, Api, Context, SimpleStreamOptions } from "@mariozechner/pi-coding-agent";
import { antigravityOAuthProvider, buildRequest, AssistantMessageEventStream, calculateCost } from "@mariozechner/pi-ai";

function isThinkingPart(part: any): boolean {
  return part.thought === true;
}

function mapStopReasonString(reason: string): string {
  switch (reason) {
    case "STOP": return "stop";
    case "MAX_TOKENS": return "length";
    default: return "error";
  }
}

function retainThoughtSignature(existing: string | undefined, incoming: string | undefined): string | undefined {
  if (typeof incoming === "string" && incoming.length > 0) return incoming;
  return existing;
}

function buildBaseOptions(model: any, options: any, apiKey: string) {
  return {
    temperature: options?.temperature,
    maxTokens: options?.maxTokens || Math.min(model.maxTokens, 32000),
    signal: options?.signal,
    apiKey: apiKey || options?.apiKey,
    cacheRetention: options?.cacheRetention,
    sessionId: options?.sessionId,
    headers: options?.headers,
    onPayload: options?.onPayload,
    maxRetryDelayMs: options?.maxRetryDelayMs,
    metadata: options?.metadata,
  };
}

function clampReasoning(effort: string): string {
  return effort === "xhigh" ? "high" : effort;
}

const ENDPOINT = "https://cloudcode-pa.googleapis.com";
const USER_AGENT = "antigravity/1.18.4 darwin/arm64";

const MAX_RETRIES = 3;
const BASE_DELAY_MS = 1000;
const MAX_EMPTY_STREAM_RETRIES = 2;
const EMPTY_STREAM_BASE_DELAY_MS = 500;

let toolCallCounter = 0;

function sleep(ms: number, signal?: AbortSignal): Promise<void> {
  return new Promise((resolve, reject) => {
    if (signal?.aborted) return reject(new Error("Request was aborted"));
    const timeout = setTimeout(resolve, ms);
    signal?.addEventListener("abort", () => {
      clearTimeout(timeout);
      reject(new Error("Request was aborted"));
    });
  });
}

function isRetryableStatus(status: number): boolean {
  return status === 429 || status === 500 || status === 502 || status === 503 || status === 504;
}

function streamAntigravity31(model: Model<Api>, context: Context, options?: SimpleStreamOptions): AssistantMessageEventStream {
  const stream = new AssistantMessageEventStream();

  (async () => {
    const output: any = {
      role: "assistant",
      content: [],
      api: "google-gemini-cli",
      provider: model.provider,
      model: model.id,
      usage: {
        input: 0, output: 0, cacheRead: 0, cacheWrite: 0, totalTokens: 0,
        cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, total: 0 },
      },
      stopReason: "stop",
      timestamp: Date.now(),
    };

    try {
      const apiKeyRaw = options?.apiKey;
      if (!apiKeyRaw) throw new Error("Antigravity 3.1 requires OAuth authentication. Use /login to authenticate.");

      let accessToken: string;
      let projectId: string;
      try {
        const parsed = JSON.parse(apiKeyRaw);
        accessToken = parsed.token;
        projectId = parsed.projectId;
      } catch {
        throw new Error("Invalid Antigravity credentials. Use /login to re-authenticate.");
      }
      if (!accessToken || !projectId) throw new Error("Missing token or projectId. Use /login to re-authenticate.");

      const base = buildBaseOptions(model, options, apiKeyRaw);
      let thinkingOpts: any = { enabled: false };
      if (options?.reasoning && model.reasoning) {
        const effort = clampReasoning(options.reasoning);
        thinkingOpts = {
          enabled: true,
          level: gemini31ThinkingLevel(effort, model.id),
        };
      }

      const requestBody = buildRequest(model, context, projectId, { ...base, thinking: thinkingOpts }, true);

      // Strip fields the 1.18.x API rejects
      delete requestBody.requestType;
      delete requestBody.userAgent;
      delete requestBody.requestId;

      options?.onPayload?.(requestBody);

      const requestHeaders: Record<string, string> = {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
        Accept: "text/event-stream",
        "User-Agent": USER_AGENT,
        "X-Goog-Api-Client": "google-cloud-sdk vscode_cloudshelleditor/0.1",
        "Client-Metadata": JSON.stringify({
          ideType: "IDE_UNSPECIFIED",
          platform: "PLATFORM_UNSPECIFIED",
          pluginType: "GEMINI",
        }),
        ...options?.headers,
      };
      const requestBodyJson = JSON.stringify(requestBody);
      const requestUrl = `${ENDPOINT}/v1internal:streamGenerateContent?alt=sse`;

      // Fetch with retry
      let response: Response | undefined;
      let lastError: Error | undefined;
      for (let attempt = 0; attempt <= MAX_RETRIES; attempt++) {
        if (options?.signal?.aborted) throw new Error("Request was aborted");
        try {
          response = await fetch(requestUrl, {
            method: "POST",
            headers: requestHeaders,
            body: requestBodyJson,
            signal: options?.signal,
          });
          if (response.ok) break;
          const errorText = await response.text();
          if (attempt < MAX_RETRIES && isRetryableStatus(response.status)) {
            await sleep(BASE_DELAY_MS * 2 ** attempt, options?.signal);
            continue;
          }
          throw new Error(`Antigravity 3.1 API error (${response.status}): ${errorText}`);
        } catch (error: any) {
          if (error?.name === "AbortError" || error?.message === "Request was aborted") throw new Error("Request was aborted");
          lastError = error instanceof Error ? error : new Error(String(error));
          if (lastError.message === "fetch failed" && lastError.cause instanceof Error) {
            lastError = new Error(`Network error: ${(lastError.cause as Error).message}`);
          }
          if (attempt < MAX_RETRIES) {
            await sleep(BASE_DELAY_MS * 2 ** attempt, options?.signal);
            continue;
          }
          throw lastError;
        }
      }
      if (!response || !response.ok) throw lastError ?? new Error("Failed to get response after retries");

      // SSE stream parsing
      let started = false;
      const ensureStarted = () => {
        if (!started) {
          stream.push({ type: "start", partial: output });
          started = true;
        }
      };
      const resetOutput = () => {
        output.content = [];
        output.usage = {
          input: 0, output: 0, cacheRead: 0, cacheWrite: 0, totalTokens: 0,
          cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, total: 0 },
        };
        output.stopReason = "stop";
        output.errorMessage = undefined;
        output.timestamp = Date.now();
        started = false;
      };

      const streamResponse = async (activeResponse: Response): Promise<boolean> => {
        if (!activeResponse.body) throw new Error("No response body");
        let hasContent = false;
        let currentBlock: any = null;
        const blocks = output.content;
        const blockIndex = () => blocks.length - 1;

        const reader = (activeResponse.body as any).getReader();
        const decoder = new TextDecoder();
        let buffer = "";

        const abortHandler = () => { void reader.cancel().catch(() => {}); };
        options?.signal?.addEventListener("abort", abortHandler);

        try {
          while (true) {
            if (options?.signal?.aborted) throw new Error("Request was aborted");
            const { done, value } = await reader.read();
            if (done) break;
            buffer += decoder.decode(value, { stream: true });
            const lines = buffer.split("\n");
            buffer = lines.pop() || "";

            for (const line of lines) {
              if (!line.startsWith("data:")) continue;
              const jsonStr = line.slice(5).trim();
              if (!jsonStr) continue;
              let chunk: any;
              try { chunk = JSON.parse(jsonStr); } catch { continue; }

              const responseData = chunk.response;
              if (!responseData) continue;

              const candidate = responseData.candidates?.[0];
              if (candidate?.content?.parts) {
                for (const part of candidate.content.parts) {
                  if (part.text !== undefined) {
                    hasContent = true;
                    const isThinking = isThinkingPart(part);

                    if (!currentBlock ||
                      (isThinking && currentBlock.type !== "thinking") ||
                      (!isThinking && currentBlock.type !== "text")) {
                      if (currentBlock) {
                        if (currentBlock.type === "text") {
                          stream.push({ type: "text_end", contentIndex: blockIndex(), content: currentBlock.text, partial: output });
                        } else {
                          stream.push({ type: "thinking_end", contentIndex: blockIndex(), content: currentBlock.thinking, partial: output });
                        }
                      }
                      if (isThinking) {
                        currentBlock = { type: "thinking", thinking: "", thinkingSignature: undefined };
                        output.content.push(currentBlock);
                        ensureStarted();
                        stream.push({ type: "thinking_start", contentIndex: blockIndex(), partial: output });
                      } else {
                        currentBlock = { type: "text", text: "" };
                        output.content.push(currentBlock);
                        ensureStarted();
                        stream.push({ type: "text_start", contentIndex: blockIndex(), partial: output });
                      }
                    }

                    if (currentBlock.type === "thinking") {
                      currentBlock.thinking += part.text;
                      currentBlock.thinkingSignature = retainThoughtSignature(currentBlock.thinkingSignature, part.thoughtSignature);
                      stream.push({ type: "thinking_delta", contentIndex: blockIndex(), delta: part.text, partial: output });
                    } else {
                      currentBlock.text += part.text;
                      currentBlock.textSignature = retainThoughtSignature(currentBlock.textSignature, part.thoughtSignature);
                      stream.push({ type: "text_delta", contentIndex: blockIndex(), delta: part.text, partial: output });
                    }
                  }

                  if (part.functionCall) {
                    hasContent = true;
                    if (currentBlock) {
                      if (currentBlock.type === "text") {
                        stream.push({ type: "text_end", contentIndex: blockIndex(), content: currentBlock.text, partial: output });
                      } else {
                        stream.push({ type: "thinking_end", contentIndex: blockIndex(), content: currentBlock.thinking, partial: output });
                      }
                      currentBlock = null;
                    }
                    const providedId = part.functionCall.id;
                    const needsNewId = !providedId || output.content.some((b: any) => b.type === "toolCall" && b.id === providedId);
                    const toolCallId = needsNewId
                      ? `${part.functionCall.name}_${Date.now()}_${++toolCallCounter}`
                      : providedId;
                    const toolCall = {
                      type: "toolCall" as const,
                      id: toolCallId,
                      name: part.functionCall.name || "",
                      arguments: part.functionCall.args ?? {},
                      ...(part.thoughtSignature && { thoughtSignature: part.thoughtSignature }),
                    };
                    output.content.push(toolCall);
                    ensureStarted();
                    stream.push({ type: "toolcall_start", contentIndex: blockIndex(), partial: output });
                    stream.push({ type: "toolcall_delta", contentIndex: blockIndex(), delta: JSON.stringify(toolCall.arguments), partial: output });
                    stream.push({ type: "toolcall_end", contentIndex: blockIndex(), toolCall, partial: output });
                  }
                }
              }

              if (candidate?.finishReason) {
                output.stopReason = mapStopReasonString(candidate.finishReason);
                if (output.content.some((b: any) => b.type === "toolCall")) {
                  output.stopReason = "toolUse";
                }
              }

              if (responseData.usageMetadata) {
                const promptTokens = responseData.usageMetadata.promptTokenCount || 0;
                const cacheReadTokens = responseData.usageMetadata.cachedContentTokenCount || 0;
                output.usage = {
                  input: promptTokens - cacheReadTokens,
                  output: (responseData.usageMetadata.candidatesTokenCount || 0) + (responseData.usageMetadata.thoughtsTokenCount || 0),
                  cacheRead: cacheReadTokens,
                  cacheWrite: 0,
                  totalTokens: responseData.usageMetadata.totalTokenCount || 0,
                  cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, total: 0 },
                };
                calculateCost(model, output.usage);
              }
            }
          }
        } finally {
          options?.signal?.removeEventListener("abort", abortHandler);
        }

        if (currentBlock) {
          if (currentBlock.type === "text") {
            stream.push({ type: "text_end", contentIndex: blockIndex(), content: currentBlock.text, partial: output });
          } else {
            stream.push({ type: "thinking_end", contentIndex: blockIndex(), content: currentBlock.thinking, partial: output });
          }
        }
        return hasContent;
      };

      let receivedContent = false;
      let currentResponse = response;
      for (let emptyAttempt = 0; emptyAttempt <= MAX_EMPTY_STREAM_RETRIES; emptyAttempt++) {
        if (options?.signal?.aborted) throw new Error("Request was aborted");
        if (emptyAttempt > 0) {
          await sleep(EMPTY_STREAM_BASE_DELAY_MS * 2 ** (emptyAttempt - 1), options?.signal);
          currentResponse = await fetch(requestUrl, {
            method: "POST",
            headers: requestHeaders,
            body: requestBodyJson,
            signal: options?.signal,
          });
          if (!currentResponse.ok) {
            const retryErrorText = await currentResponse.text();
            throw new Error(`Antigravity 3.1 API error (${currentResponse.status}): ${retryErrorText}`);
          }
        }
        if (await streamResponse(currentResponse)) {
          receivedContent = true;
          break;
        }
        if (emptyAttempt < MAX_EMPTY_STREAM_RETRIES) resetOutput();
      }

      if (!receivedContent) throw new Error("Antigravity 3.1 API returned an empty response");
      if (options?.signal?.aborted) throw new Error("Request was aborted");
      if (output.stopReason === "aborted" || output.stopReason === "error") throw new Error("An unknown error occurred");

      stream.push({ type: "done", reason: output.stopReason, message: output });
      stream.end();
    } catch (error: any) {
      for (const block of output.content) {
        if ("index" in block) delete block.index;
      }
      output.stopReason = options?.signal?.aborted ? "aborted" : "error";
      output.errorMessage = error instanceof Error ? error.message : JSON.stringify(error);
      stream.push({ type: "error", reason: output.stopReason, error: output });
      stream.end();
    }
  })();

  return stream;
}

function gemini31ThinkingLevel(effort: string, modelId: string): string {
  if (modelId.includes("3.1-pro")) {
    switch (effort) {
      case "minimal":
      case "low":
        return "LOW";
      case "medium":
      case "high":
        return "HIGH";
    }
  }
  switch (effort) {
    case "minimal": return "MINIMAL";
    case "low": return "LOW";
    case "medium": return "MEDIUM";
    case "high": return "HIGH";
  }
  return "MEDIUM";
}

export default function (pi: ExtensionAPI) {
  pi.registerProvider("antigravity-31", {
    baseUrl: ENDPOINT,
    api: "google-gemini-cli",
    oauth: antigravityOAuthProvider,
    streamSimple: streamAntigravity31,
    models: [
      {
        id: "gemini-3.1-pro-high",
        name: "Gemini 3.1 Pro High (Antigravity 3.1)",
        reasoning: true,
        input: ["text", "image"],
        cost: { input: 2, output: 12, cacheRead: 0.2, cacheWrite: 2.375 },
        contextWindow: 1048576,
        maxTokens: 65535,
      },
      {
        id: "gemini-3.1-pro-low",
        name: "Gemini 3.1 Pro Low (Antigravity 3.1)",
        reasoning: true,
        input: ["text", "image"],
        cost: { input: 2, output: 12, cacheRead: 0.2, cacheWrite: 2.375 },
        contextWindow: 1048576,
        maxTokens: 65535,
      },
    ],
  });
}
