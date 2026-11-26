/**
 * telegram.ts — the ONE private Telegram bot for both Ishtar agents.
 *
 * Webhook: POST /telegram with Telegram's `X-Telegram-Bot-Api-Secret-Token`
 * header (= TELEGRAM_WEBHOOK_SECRET, constant-time compared). Locked to the
 * founder: TELEGRAM_FOUNDER_ID if set, else the first private chat that sends
 * `/start <TELEGRAM_PAIRING_CODE>`. `/operator` and `/intern` switch who answers
 * (remembered per chat); every reply is prefixed with the agent that answered.
 */
export interface TgUpdate {
  update_id: number;
  message?: {
    message_id: number;
    from?: { id: number; is_bot?: boolean; username?: string };
    chat: { id: number; type: string };
    text?: string;
  };
}

const API = "https://api.telegram.org";

/** Send plain text (chunked under Telegram's 4096 limit). Never logs the token. */
export async function tgSend(token: string | undefined, chatId: number | string, text: string): Promise<boolean> {
  if (!token) return false;
  const body = String(text ?? "").trim() || "(empty)";
  let ok = true;
  for (let i = 0; i < body.length; i += 3900) {
    try {
      const r = await fetch(`${API}/bot${token}/sendMessage`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ chat_id: chatId, text: body.slice(i, i + 3900), disable_web_page_preview: true }),
      });
      ok = ok && r.ok;
    } catch {
      ok = false;
    }
  }
  return ok;
}

export async function tgTyping(token: string | undefined, chatId: number | string): Promise<void> {
  if (!token) return;
  try {
    await fetch(`${API}/bot${token}/sendChatAction`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ chat_id: chatId, action: "typing" }),
    });
  } catch {
    /* cosmetic */
  }
}

export type AgentMode = "operator" | "intern";
export const PREFIX: Record<AgentMode, string> = { operator: "🜂 operator › ", intern: "🐦‍⬛ intern › " };

export const HELP = [
  "One bot, two agents.",
  "/operator — talk to Ishtar (operator)",
  "/intern — talk to the Moltbook intern",
  "/who — which agent is answering",
  "Intern commands (in /intern mode): /status · /pause · /resume · /tick · /post <submolt> | <title> | <body>",
].join("\n");
