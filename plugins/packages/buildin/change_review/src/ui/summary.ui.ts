import type { ComposeDslContext, ComposeNode } from "../../../../../types/compose-dsl";
import { fileIcon } from "../icons";
import { fileIdentity, reviewForMessage, type ReviewFile, type ReviewMessage } from "../model";

const ROUTE = "toolpkg:com.operit.change_review:ui:workspace";

/** Keeps file paths and line changes readable without decorative color blocks. */
export default function Summary(ctx: ComposeDslContext): ComposeNode {
  const [message] = ctx.useState<ReviewMessage | null>("message", null);
  const [chatId] = ctx.useState("chatId", "");
  const [locale] = ctx.useState("locale", "zh");
  const [streaming] = ctx.useState("isStreaming", false);
  const [expanded, setExpanded] = ctx.useState("files-expanded", true);
  const { UI, Modifier: M } = ctx;
  const c = ctx.MaterialTheme.colorScheme;
  const en = locale.startsWith("en");
  const dark = ctx.Theme.getCurrent().brightness === "dark";
  const addedColor = dark ? "#FF8DD3A8" : "#FF267344";
  const removedColor = dark ? "#FFF0A5A0" : "#FFB23D38";
  const files = ctx.useMemo("review", () => message === null || message.sender !== 'ai' || streaming ? [] : reviewForMessage(message), [message, streaming]);
  if (message === null || message.sender !== "ai" || streaming || files.length === 0) return UI.Spacer({ width: 0, height: 0 });
  const totals = files.reduce((sum, file) => ({ additions: sum.additions + file.additions, deletions: sum.deletions + file.deletions }), { additions: 0, deletions: 0 });

  /** Opens the same plugin's full review with the selected file ordered first. */
  async function open(file?: ReviewFile): Promise<void> {
    await ctx.navigate(ROUTE, {
      chatId, messageTimestamp: message!.timestamp, variantIndex: message!.variantIndex,
      files: file === undefined ? files : [file, ...files.filter(item => item.path !== file.path)],
    });
  }

  /** Renders non-zero diff counts cleanly (hiding redundant −0 noise). */
  function count(value: number, added: boolean): ComposeNode {
    return UI.Text({ inheritStyle: true, text: `${added ? "+" : "−"}${value}`,
      color: value === 0 ? c.onSurfaceVariant : added ? addedColor : removedColor,
      fontWeight: "600", fontSize: 12, fontFamily: "monospace" });
  }

  /** Compacts deep virtual/system prefixes into clean project-relative directory labels. */
  function compactDirectory(directory: string): string {
    const normalized = directory.replace(/\\/g, "/").replace(/\/+$/, "");
    if (!normalized) return "";
    const parts = normalized.split("/").filter(Boolean);
    if (parts.length <= 2) return `${normalized}/`;
    const isSystemPrefix = parts[0] === "virtual" || parts[0] === "storage" || parts[0] === "data" || parts[0] === "Users";
    if (isSystemPrefix) {
      return `${parts.slice(-1)[0]}/`;
    }
    return `${parts.slice(-2).join("/")}/`;
  }

  /** Every row keeps its filename, compact parent path and clean change counts visible. */
  function fileRow(file: ReviewFile): ComposeNode {
    const { name, directory } = fileIdentity(file.path);
    const shortDir = compactDirectory(directory);
    return UI.InkWell({ shape: { cornerRadius: 8 }, onClick: () => open(file) },
      UI.Tooltip({ message: `${en ? "View changes" : "查看变更"} · ${file.path}`, waitMillis: 400 },
        UI.Row({ modifier: M.padding(12, 9), verticalAlignment: "center" }, [
          UI.Svg({ source: fileIcon(name), width: 15, height: 15 }),
          UI.Spacer({ width: 9 }),
          UI.RichText({ weight: 1, maxLines: 1, overflow: "ellipsis", spans: [
            { text: name, fontSize: 12.5, fontWeight: "500", color: c.onSurface },
            ...(shortDir.length === 0 ? [] : [
              { text: "  " },
              { text: shortDir, fontSize: 11.5, color: c.onSurfaceVariant },
            ]),
          ] }),
          UI.Spacer({ width: 10 }),
          ...(file.additions > 0 || file.deletions === 0 ? [count(file.additions, true)] : []),
          ...(file.additions > 0 && file.deletions > 0 ? [UI.Spacer({ width: 8 })] : []),
          ...(file.deletions > 0 ? [count(file.deletions, false)] : []),
          UI.Spacer({ width: 8 }),
          UI.Icon({ name: "chevron_right_rounded", size: 14, tint: c.onSurfaceVariant }),
        ])));
  }

  const header = UI.InkWell({
    shape: { topLeft: 14, topRight: 14, bottomLeft: expanded ? 0 : 14, bottomRight: expanded ? 0 : 14 },
    onClick: () => setExpanded(!expanded),
  }, UI.Row({ modifier: M.padding(12, 9), verticalAlignment: "center" }, [
    UI.Icon({ name: "difference_outlined", size: 14, tint: c.onSurfaceVariant }),
    UI.Spacer({ width: 7 }),
    UI.FlowRow({ weight: 1, spacing: 7, runSpacing: 4, itemVerticalAlignment: "center" }, [
      UI.Text({ maxLines: 1, overflow: "ellipsis", text: en ? `${files.length} ${files.length === 1 ? "file changed" : "files changed"}` : `${files.length} 个文件变更`, style: "labelMedium", color: c.onSurface, fontWeight: "500" }),
      ...(totals.additions > 0 || totals.deletions === 0 ? [count(totals.additions, true)] : []),
      ...(totals.deletions > 0 ? [count(totals.deletions, false)] : []),
    ]),
    UI.Spacer({ width: 8 }),
    UI.Tooltip({ message: en ? "Undo" : "撤销", waitMillis: 400 },
      UI.TextButton({ compact: true, contentColor: c.onSurfaceVariant, contentPadding: { horizontal: 6, vertical: 5 },
        onClick: () => ({ type: "toolpkg.message.rollback" }) }, [
        UI.Text({ inheritStyle: true, text: en ? "Undo" : "撤销", fontSize: 12 }),
      ])),
    UI.Spacer({ width: 4 }),
    UI.InkWell({ shape: { cornerRadius: 6 }, onClick: () => open() },
      UI.Box({ modifier: M.padding(6, 5) },
        UI.Text({ inheritStyle: true, text: en ? "Review" : "审查", fontSize: 12, fontWeight: "600", color: c.onSurface }))),
    UI.Spacer({ width: 6 }),
    UI.Icon({ name: "keyboard_arrow_down", size: 15, tint: c.onSurfaceVariant, turns: expanded ? 0.5 : 0, durationMillis: 200 }),
  ]));
  const body = UI.Box({ animation: { animateContentSize: true, durationMillis: 220, curve: "easeOutCubic", alignment: "topCenter" } },
    expanded ? UI.Column({ fillMaxWidth: true }, [
      UI.Divider({ height: 1, thickness: 0.7, color: c.outlineVariant.copy({ alpha: 0.45 }) }),
      UI.Box({ modifier: M.heightIn(0, 240) },
        UI.ScrollArea({ thumbVisibility: files.length > 5 },
          UI.Column({ modifier: M.padding(4, 2), fillMaxWidth: true }, files.map(fileRow)))),
    ]) : UI.Spacer({ height: 0 }));
  return UI.Box({ modifier: M.fillMaxWidth().padding(14, 6, 14, 4) },
    UI.Card({ themeSurface: "card", material: false, containerColor: c.surfaceContainer,
      shape: { cornerRadius: 14 }, border: { color: c.outlineVariant, alpha: 0.55, width: 0.8 } },
      UI.Column({ fillMaxWidth: true }, [header, body])));
}
