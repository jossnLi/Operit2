import type { ComposeDslContext, ComposeNode } from "../../../../types/compose-dsl";
import type { Request, RequestOutput } from "./model";

/** Calls the sole main-runtime service; UI runtimes never own persistence. */
export function uiRequest<R extends Request>(input: R): Promise<RequestOutput<R>> {
  return ToolPkg.ipc.call<R, RequestOutput<R>>("character-memory.request", input, { targetRuntime: "main" });
}

/** Keeps asynchronous callbacks on the current state instead of a captured render. */
export function uiState<T extends object>(ctx: ComposeDslContext, key: string, initial: T) {
  const [state, setState] = ctx.useState<T>(key, initial);
  const live = ctx.useRef(key + ":live", state); live.current = state;
  /** Publishes one immutable patch while preserving changes made by other callbacks. */
  function update(patch: Partial<T>): void { live.current = { ...live.current, ...patch }; setState(live.current); }
  return { state, live, update };
}

/** Reads one explicitly selected JSON document through the host VFS boundary. */
export async function readUiJson(ctx: ComposeDslContext): Promise<string | null> {
  const result = await ctx.openFilePicker({ picker: "document", allowMultiple: false, mimeTypes: ["application/json"] });
  if (result.cancelled) return null;
  if (result.files.length !== 1) throw new Error("请选择一个 JSON 文件");
  const file = await Tools.Files.read(result.files[0].path);
  const content = file.content.replace(/^\uFEFF/, "");
  if (content.trim() === "") throw new Error("所选 JSON 文件为空");
  return content;
}

/** Validates numeric drafts only on submission so incomplete input remains editable. */
export function uiNumber(value: string, label: string, min: number, max = Infinity, integer = false): number {
  const number = Number(value);
  if (value.trim() === "" || !Number.isFinite(number) || number < min || number > max || integer && !Number.isInteger(number)) throw new Error(label + "的范围或格式无效");
  return number;
}

/** Converts a date-only draft into an inclusive local-day boundary. */
export function uiDate(value: string, end: boolean): number | null {
  if (value === "") return null;
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) throw new Error("日期格式应为 YYYY-MM-DD");
  const [year, month, day] = value.split("-").map(Number), date = new Date(year, month - 1, day);
  if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day || date.getTime() < 0) throw new Error("日期无效");
  if (end) { date.setDate(date.getDate() + 1); return date.getTime() - 1; }
  return date.getTime();
}

/** Builds shared Material controls with wrapping actions and bounded lazy bodies. */
export function nativeUi(ctx: ComposeDslContext, enabled = true) {
  const colors = ctx.MaterialTheme.colorScheme;
  const [size, setSize] = ctx.useState("character-ui-size", { width: 0, height: 0 });
  const measure = ctx.Modifier.onSizeChanged(value => { if (value.width !== size.width || value.height !== size.height) setSize(value); });
  /** Creates readable text in the current Material palette. */
  function text(value: string, title = false, key?: string): ComposeNode { return ctx.UI.Text({ key, text: value, style: title ? "titleMedium" : "bodyMedium", color: title ? colors.onSurface : colors.onSurfaceVariant }); }
  /** Creates a stable keyed action with an explicit busy state. */
  function button(key: string, label: string, action: () => unknown, active = true): ComposeNode {
    return ctx.UI.TextButton({ key, height: 38, text: label, enabled: enabled && active, onClick: action as () => Promise<void> });
  }
  /** Matches the original filled submit control in modal footers. */
  function primary(key: string, label: string, action: () => unknown, active = true): ComposeNode {
    return ctx.UI.Button({ key, height: 38, text: label, enabled: enabled && active, onClick: action as () => Promise<void> });
  }
  /** Preserves the original compact icon-only entry and its accessible tooltip. */
  function iconButton(key: string, label: string, name: string, action: () => unknown, active = true): ComposeNode {
    return ctx.UI.IconButton({ key, tooltip: label, width: 32, height: 32, enabled: enabled && active, contentPadding: { horizontal: 6, vertical: 6 }, onClick: action as () => Promise<void> }, ctx.UI.Icon({ name, size: 20, tint: colors.onSurfaceVariant }));
  }
  /** Section action: plain 11.5 text, no icon and no accent colour. */
  function sectionAction(key: string, label: string, _name: string, action: () => unknown, active = true): ComposeNode {
    return ctx.UI.TextButton({ key, height: 28, enabled: enabled && active, contentPadding: { horizontal: 6, vertical: 2 }, onClick: action as () => Promise<void> }, ctx.UI.Text({ text: label, fontSize: 11.5, color: colors.onSurfaceVariant }));
  }
  /** Settings section: an 11pt caption outside one recessed, hairline-bordered block. */
  function section(key: string, title: string, _name: string, controls: ComposeNode[], children: ComposeNode[], first = false): ComposeNode {
    const line = colors.outlineVariant.copy({ alpha: 0.55 });
    const rule = colors.outlineVariant.copy({ alpha: 0.35 });
    return ctx.UI.Box({ key, fillMaxWidth: true, paddingBottom: 4 }, ctx.UI.Column({ fillMaxWidth: true, spacing: 0 }, [
      ctx.UI.Spacer({ height: first ? 4 : 14 }),
      ctx.UI.Row({ fillMaxWidth: true, paddingHorizontal: 2, paddingBottom: 6, spacing: 8, verticalAlignment: "center" }, [
        ctx.UI.Text({ text: title, fontSize: 12, fontWeight: "600", color: colors.onSurfaceVariant, weight: 1 }),
        ctx.UI.FlowRow({ spacing: 4, runSpacing: 2, itemVerticalAlignment: "center" }, controls),
      ]),
      ctx.UI.Surface({ fillMaxWidth: true, color: colors.surfaceContainerLow.copy({ alpha: 0.86 }), shape: { cornerRadius: 16 }, modifier: ctx.Modifier.border(1, line, { cornerRadius: 16 }) },
        ctx.UI.Column({ fillMaxWidth: true, spacing: 0 }, children.flatMap((child, index) => index === 0 ? [child] : [ctx.UI.Box({ fillMaxWidth: true, height: 1, paddingHorizontal: 14 }, ctx.UI.Box({ fillMaxSize: true, modifier: ctx.Modifier.background(rule) })), child]))),
    ]));
  }
  /** Entity row inside a section block: clean icon without backdrop container, 13/500 title, text actions. */
  function tile(key: string, title: string, subtitle: string, badges: string[], controls: ComposeNode[], active = false, onClick?: () => void, avatar?: string | null, name = "PersonOutline", portraitNode?: ComposeNode): ComposeNode {
    const portrait = portraitNode ?? (avatar
      ? ctx.UI.Image({ uri: avatar, width: 30, height: 30, contentScale: "crop", modifier: ctx.Modifier.clip({ type: "circle" }) })
      : ctx.UI.Icon({ name, size: 22, tint: active ? colors.primary : colors.onSurfaceVariant }));
    const content = ctx.UI.Row({ key: key + "-open", weight: 1, verticalAlignment: "center", spacing: 10, ...(enabled && onClick ? { onClick } : {}) }, [
      portrait,
      ctx.UI.Column({ weight: 1, spacing: 3 }, [
        ctx.UI.Text({ text: title, fontSize: 13, fontWeight: "500", maxLines: 1, overflow: "ellipsis" }),
        ...(subtitle === "" ? [] : [ctx.UI.Text({ text: subtitle, fontSize: 10.5, color: colors.onSurfaceVariant.copy({ alpha: 0.58 }), maxLines: 1, overflow: "ellipsis" })]),
        ...(badges.length === 0 ? [] : [ctx.UI.FlowRow({ spacing: 8, runSpacing: 3, itemVerticalAlignment: "center" }, badges.map(badge))]),
      ]),
    ]);
    const body = size.width > 440
      ? ctx.UI.Row({ fillMaxWidth: true, paddingHorizontal: 14, paddingVertical: 10, spacing: 10, verticalAlignment: "center" }, [content, ctx.UI.Row({ spacing: 4, verticalAlignment: "center" }, controls)])
      : ctx.UI.Column({ fillMaxWidth: true, paddingHorizontal: 14, paddingVertical: 10, spacing: 8 }, [content, ctx.UI.Row({ horizontalArrangement: "end", spacing: 6 }, controls)]);
    return ctx.UI.Box({ key, fillMaxWidth: true }, body);
  }
  /** Metadata inside a row degrades to 10.5 grey text; no pill and no accent. */
  function badge(label: string): ComposeNode {
    return ctx.UI.Text({ text: label, fontSize: 10.5, color: colors.onSurfaceVariant.copy({ alpha: 0.58 }), maxLines: 1 });
  }
  /** Marks the current selection with the same compact badge used in metadata rows. */
  function activePill(): ComposeNode { return badge("当前使用"); }
  /** Empty-state line inside a section block: 15 horizontal, 13 vertical, 11.5 grey. */
  function note(message: string): ComposeNode {
    // Text takes `lineHeight` for its metric multiplier; a `height` prop would be
    // read as a fixed box height and squash the line out of sight.
    return ctx.UI.Box({ fillMaxWidth: true, paddingHorizontal: 15, paddingVertical: 13 }, ctx.UI.Text({ text: message, fontSize: 11.5, color: colors.onSurfaceVariant.copy({ alpha: 0.62 }), lineHeight: 1.6 }));
  }
  /** Wraps action controls at narrow phone widths instead of shrinking labels. */
  function actions(children: ComposeNode[]): ComposeNode { return ctx.UI.FlowRow({ fillMaxWidth: true, spacing: 4, runSpacing: 4 }, children); }
  /** Creates a native retained text field with room for its floating label. */
  function field(key: string, label: string, value: string, change: (value: string) => void, lines = 1): ComposeNode {
    return ctx.UI.Box({ key: key + "-box", fillMaxWidth: true, paddingTop: 8, paddingBottom: 8 }, ctx.UI.TextField({ key, label, value, readOnly: !enabled, decoration: { filled: false, isDense: true, cornerRadius: 8, borderColor: colors.outline, focusedBorderColor: colors.primary, contentPadding: { horizontal: 12, vertical: 14 } }, style: { fontSize: 14 }, singleLine: lines === 1, minLines: lines, maxLines: lines === 1 ? 1 : Math.max(lines, 12), onValueChange: value => { if (enabled) change(value); }, fillMaxWidth: true }));
  }
  /** Puts a descriptive label beside the native switch. */
  function toggle(key: string, label: string, checked: boolean, change: (checked: boolean) => unknown): ComposeNode {
    return ctx.UI.Row({ key: key + "-row", fillMaxWidth: true, verticalAlignment: "center", spacing: 12, paddingVertical: 8 }, [ctx.UI.Text({ text: label, weight: 1 }), ctx.UI.Switch({ key, checked, enabled, onCheckedChange: change as (checked: boolean) => Promise<void> })]);
  }
  /** Gives every lazy row a stable identity and keeps outlined fields inside the clip. */
  function list(key: string, children: ComposeNode[]): ComposeNode {
    return ctx.UI.LazyColumn({ key, weight: 1, fillMaxWidth: true }, children.map((child, index) => ctx.UI.Box({ key: key + ":" + String(child.props?.key ?? index), fillMaxWidth: true, paddingHorizontal: 16, paddingVertical: 6 }, child)));
  }
  /** Displays one selectable configuration without implementing a second dropdown host. */
  function choices(key: string, label: string, selected: string, options: readonly { id: string; label: string }[], change: (id: string) => void): ComposeNode {
    return ctx.UI.Column({ key, fillMaxWidth: true, spacing: 4 }, [...(label === "" ? [] : [text(label)]), ctx.UI.FlowRow({ spacing: 6, runSpacing: 6 }, options.map(option => ctx.UI.FilterChip({ key: key + ":" + option.id, selected: selected === option.id, enabled, label: ctx.UI.Text({ text: option.label, fontSize: 13 }), onClick: () => change(option.id) })))]);
  }
  /** Groups a title, descriptive content and wrapping controls in one native surface. */
  function card(key: string, title: string, description: string, controls: ComposeNode[], onClick?: () => void, avatar?: string | null): ComposeNode {
    return ctx.UI.Surface({ key, fillMaxWidth: true, color: colors.surfaceContainer, shape: { cornerRadius: 16 } }, ctx.UI.Column({ fillMaxWidth: true, padding: 16, spacing: 8 }, [
      ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 12, ...(enabled && onClick ? { onClick } : {}) }, [
        ...(avatar ? [ctx.UI.Image({ uri: avatar, width: 44, height: 44, contentScale: "crop", modifier: ctx.Modifier.clip({ cornerRadius: 12 }) })] : []),
        ctx.UI.Column({ weight: 1, spacing: 4 }, [text(title, true), ...(description === "" ? [] : [text(description)])]),
      ]), actions(controls),
    ]));
  }
  /** Uses the existing native popup host for compact toolbar menus. */
  function menu(key: string, label: string, name: string, entries: readonly { key: string; label: string; name: string; action: () => unknown; enabled?: boolean }[], iconOnly = false, style?: { height?: number; paddingHorizontal?: number; fontSize?: number; color?: typeof colors.onSurface }): ComposeNode {
    const height = style?.height ?? 28;
    const paddingHorizontal = style?.paddingHorizontal ?? 6;
    const fontSize = style?.fontSize ?? 11.5;
    const textColor = style?.color ?? colors.onSurfaceVariant;
    return ctx.UI.MenuAnchor({ key, tooltip: label, itemHeight: 40, items: entries.map(entry => ({ enabled: enabled && entry.enabled !== false })), anchor: ctx.UI.Row({ height, paddingHorizontal, spacing: 4, verticalAlignment: "center" }, [ctx.UI.Text({ text: label, fontSize, color: textColor }), ctx.UI.Icon({ name: "ExpandMore", size: fontSize >= 13 ? 16 : 14, tint: textColor })]), onSelect: async index => { const entry = entries[index]; if (enabled && entry !== undefined && entry.enabled !== false) await entry.action(); } }, entries.map(entry => ctx.UI.Row({ key: entry.key, spacing: 10, verticalAlignment: "center" }, [ctx.UI.Text({ text: entry.label, fontSize: 13 })])));
  }
  /** Preserves select controls as dropdowns, including their original option order. */
  function choose(key: string, label: string, selected: string, options: readonly { id: string; label: string }[], change: (id: string) => void, compact = false): ComposeNode {
    if (compact) return ctx.UI.MenuAnchor({ key, tooltip: label, items: options.map(() => ({ enabled })), anchor: ctx.UI.Row({ height: 32, paddingHorizontal: 10, spacing: 8, verticalAlignment: "center", modifier: ctx.Modifier.border(1, colors.outlineVariant, { cornerRadius: 8 }) }, [ctx.UI.Icon({ name: "FolderOutlined", size: 16 }), ctx.UI.Text({ text: options.find(option => option.id === selected)!.label, fontSize: 13 }), ctx.UI.Icon({ name: "KeyboardArrowDown", size: 16 })]), onSelect: index => { if (enabled && options[index] !== undefined) change(options[index].id); } }, options.map(option => ctx.UI.Text({ text: option.label, fontSize: 13 })) );
    return ctx.UI.Box({ key: key + "-box", fillMaxWidth: true, paddingTop: 8, paddingBottom: 8 }, ctx.UI.DropdownMenu({ key, label, text: options.find(option => option.id === selected)?.label ?? selected, enabled, fillMaxWidth: true, onClick: index => { if (enabled && options[index] !== undefined) change(options[index].id); } }, options.map(option => ctx.UI.Text({ text: option.label, paddingVertical: 8 }))));
  }
  /** Preserves the memory editor's 0.01 precision score slider. */
  function score(key: string, label: string, value: string, change: (value: string) => void): ComposeNode {
    return ctx.UI.Column({ fillMaxWidth: true, spacing: 4 }, [text(label + " " + Number(value).toFixed(2)), ctx.UI.Slider({ key, fillMaxWidth: true, enabled, min: 0, max: 1, divisions: 100, value: Number(value), label: Number(value).toFixed(2), onValueChange: number => change(number.toFixed(2)) })]);
  }
  /** Keeps the web modal's bounds, fixed heading and fixed footer in the native host. */
  function dialog(key: string, title: string, body: ComposeNode, footer: ComposeNode[], close: () => void, variant: "compact" | "normal" | "large" | "graph" = "normal", onLoad?: () => Promise<void>, header?: ComposeNode, desiredHeight?: number): ComposeNode {
    const phone = size.width <= 600, margin = phone && variant === "graph" ? 0 : phone ? 24 : 48;
    const width = Math.max(0, Math.min(variant === "compact" ? 500 : variant === "graph" ? 1400 : 760, size.width - margin));
    const height = Math.max(0, Math.min(desiredHeight ?? (variant === "compact" ? 240 : variant === "normal" ? 620 : variant === "large" ? 820 : size.height), size.height - margin));
    return ctx.UI.Dialog({ key, onLoad, closeOnDismissRequest: false, onDismissRequest: () => { if (enabled) close(); }, containerColor: colors.surface.copy({ alpha: 0 }), properties: { fullscreen: true, usePlatformDefaultWidth: false, dismissOnClickOutside: false } }, ctx.UI.Surface({ width, height, color: colors.surface, shape: { cornerRadius: phone && variant === "graph" ? 0 : phone ? 18 : 20 } }, ctx.UI.Column({ fillMaxSize: true }, [
      header ?? ctx.UI.Row({ fillMaxWidth: true, paddingStart: phone ? 18 : 22, paddingTop: phone ? 16 : 18, paddingEnd: 12, paddingBottom: 10, verticalAlignment: "center" }, [ctx.UI.Text({ text: title, fontSize: 15, fontWeight: "600", weight: 1 }), iconButton(key + "-close", "关闭", "Close", close)]),
      ...(enabled ? [] : [ctx.UI.LinearProgressIndicator({ fillMaxWidth: true })]),
      ctx.UI.Box({ weight: 1, fillMaxWidth: true }, body),
      ...(footer.length === 0 ? [] : [ctx.UI.FlowRow({ fillMaxWidth: true, paddingHorizontal: 18, paddingTop: 12, paddingBottom: 18, horizontalArrangement: "end", spacing: 8, runSpacing: 8 }, footer)]),
    ])));
  }
  /** Capsule segmented selector matching the modern AI app pill bar. */
  function segmented(
    key: string,
    options: readonly { id: string; label: string; icon?: string; count?: number }[],
    selected: string,
    onSelect: (id: string) => void,
  ): ComposeNode {
    return ctx.UI.Surface(
      { key, fillMaxWidth: true, height: 40, color: colors.surfaceContainerHigh, shape: { cornerRadius: 12 } },
      ctx.UI.Row({ fillMaxSize: true, padding: 3, spacing: 2, verticalAlignment: "center" }, options.map(option => {
        const isSelected = option.id === selected;
        return ctx.UI.Surface(
          {
            key: key + ":" + option.id,
            weight: 1,
            fillMaxHeight: true,
            color: isSelected ? colors.surface : colors.surface.copy({ alpha: 0 }),
            shape: { cornerRadius: 9 },
            ...(isSelected ? { shadowElevation: 1 } : {}),
            ...(enabled ? { onClick: () => onSelect(option.id) } : {}),
          },
          ctx.UI.Row({ fillMaxSize: true, horizontalArrangement: "center", verticalAlignment: "center", spacing: 6 }, [
            ...(option.icon ? [ctx.UI.Icon({ name: option.icon, size: 15, tint: isSelected ? colors.onSurface : colors.onSurfaceVariant })] : []),
            ctx.UI.Text({ text: option.label, fontSize: 13.5, fontWeight: isSelected ? "600" : "500", color: isSelected ? colors.onSurface : colors.onSurfaceVariant }),
            ...(option.count === undefined ? [] : [
              ctx.UI.Surface(
                { color: colors.surfaceContainerHighest, shape: { cornerRadius: 999 } },
                ctx.UI.Text({ text: String(option.count), fontSize: 11, fontWeight: "600", color: colors.onSurfaceVariant, paddingHorizontal: 7, paddingVertical: 1 }),
              ),
            ]),
          ]),
        );
      })),
    );
  }
  return { primary, menu, size, measure, choose, score, dialog, text, button, iconButton, sectionAction, section, tile, note, activePill, actions, field, toggle, list, choices, card, segmented };
}
