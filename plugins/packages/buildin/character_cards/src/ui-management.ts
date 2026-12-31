import type { ComposeDslContext, ComposeNode } from "../../../../types/compose-dsl";
import type { BindableChat, Card, Snapshot, StoreValues } from "./model";
import { renderManagedEntityScreen, type ManagedEntityRequest, type NativeEntityInput } from "./ui-entity-native";
import { initializationRecoveryUi } from "./ui-initialization-recovery";
import { nativeUi, readUiJson, uiRequest, uiState } from "./ui-controls";
import { renderMemoryWorkspace, type MemoryTarget } from "./ui-memory-workspace";
import { groupPortrait, renderGroupAvatar } from "./group-avatar";
import { requireChatSelection } from "./chat-bindings";

interface BindingDraft { selection: string; query: string; unbound: boolean; chats: BindableChat[]; selected: string[]; failures: Record<string, string>; completed: number; total: number }
type ManagementPanel = { type: "store"; store: StoreValues; create: boolean }
  | { type: "delete-store"; id: string; name: string }
  | { type: "import"; entity: "card" | "group"; format: "operit" | "tavern" }
  | { type: "binding"; draft: BindingDraft };
interface ManagementState { snapshot: Snapshot | null; busy: boolean; error: string; notice: string; panel: ManagementPanel | null; memory: MemoryTarget | null; navigation: number; defaultAvatar: string | null; query: string }

/** Resolves the memory owner selected in the persisted character configuration. */
export function cardMemoryTarget(card: Card): MemoryTarget {
  if (card.memoryBindingMode === "SHARED") {
    if (card.sharedMemoryId === null) throw new Error("请先为角色绑定共享记忆库");
    return { ownerKey: "shared:" + card.sharedMemoryId, name: card.name };
  }
  return { ownerKey: "character:" + card.id, name: card.name };
}

/** Names a persisted chat binding without substituting the current global role. */
export function chatBindingLabel(selection: string | null, snapshot: Snapshot): string {
  if (selection === null) return "未绑定角色";
  if (selection === "model:chat") return "仅使用模型";
  for (const card of snapshot.cards) if (selection === "card:" + card.id) return card.name;
  for (const group of snapshot.groups) if (selection === "group:" + group.id) return "群组 · " + group.name;
  return "原角色已失效";
}

/** Resolves a GitHub Lucide-mapped official icon matching the character scenario. */
function resolveCardIcon(card: Card, isDefault = false): string {
  if (isDefault || card.id === "default" || card.name === "Operit") return "SmartToyOutlined";
  const text = `${card.name} ${card.description}`.toLowerCase();
  if (/代码|审查|编程|开发|架构|code|dev|review|engineer/.test(text)) return "Code";
  if (/学术|论文|润色|写作|文档|研究|阅读|paper|academic|book|write/.test(text)) return "MenuBookOutlined";
  if (/军师|策略|分析|建议|顾问|思考|规划|idea|strategy|coach/.test(text)) return "LightbulbOutline";
  return "PersonOutline";
}

/** Resolves a GitHub Lucide-mapped official icon matching the group scenario. */
function resolveGroupIcon(group: Snapshot["groups"][number]): string {
  const text = `${group.name} ${group.description ?? ""}`.toLowerCase();
  if (/讨论|圆桌|对话|chat|discuss|forum|debate/.test(text)) return "ForumOutlined";
  return "GroupOutlined";
}

/** Owns both management routes entirely in DSL, reusing the existing entity editor. */
export function renderManagement(ctx: ComposeDslContext, view: "characters" | "memory"): ComposeNode {
  const { state, live, update } = uiState<ManagementState>(ctx, "management:" + view, { snapshot: null, busy: false, error: "", notice: "", panel: null, memory: null, navigation: 0, defaultAvatar: null, query: "" });
  const [managed, setManaged] = ctx.useState<ManagedEntityRequest | null>("managed-entity", null);
  const sequence = ctx.useRef("management-entity-sequence", 0);
  const recovery = initializationRecoveryUi(ctx, () => { void load(); });
  const ui = nativeUi(ctx, !state.busy);
  /** Serializes foreground operations and keeps failures visible beside their draft. */
  async function act(operation: () => Promise<void>): Promise<void> {
    if (live.current.busy) return;
    update({ busy: true, error: "", notice: "" });
    try { await operation(); } catch (error) { update({ error: String(error) }); }
    finally { update({ busy: false }); }
  }
  /** Refreshes the canonical aggregate without discarding local navigation or drafts. */
  async function refresh(): Promise<void> { update({ snapshot: await uiRequest({ action: "snapshot" }) }); }
  /** Loads management data and the packaged avatar independently of network resources. */
  async function load(): Promise<void> {
    await act(async () => { try { await refresh(); } catch (error) { recovery.reportFailure(error); throw error; } });
    try { update({ defaultAvatar: await ToolPkg.readResource("character_default_avatar", "operit-avatar.png") }); }
    catch (error) { update({ error: String(error) }); }
  }
  /** Opens the one existing native editor with a fresh request-scoped draft. */
  function entity(input: NativeEntityInput): void {
    if (live.current.busy) return;
    setManaged({ requestId: "management-" + (++sequence.current), input });
  }
  /** Refreshes list records after an entity transaction completes. */
  function finishEntity(result: { operation: "saved" | "deleted"; id: string } | null): void {
    setManaged(null); if (result !== null) void act(refresh);
  }
  /** Retains the selected owner explicitly when moving into memory management. */
  function memory(target: MemoryTarget, initial: "browse" | "profile" | "settings" = "browse"): void { update({ memory: { ...target, initial }, navigation: live.current.navigation + 1, error: "" }); }
  /** Opens a batch picker only after the canonical conversation list is available. */
  async function bindings(selection: string): Promise<void> {
    await act(async () => { update({ panel: { type: "binding", draft: { selection, query: "", unbound: false, chats: await uiRequest({ action: "listBindableChats" }), selected: [], failures: {}, completed: 0, total: 0 } } }); });
  }
  /** Applies draft changes without capturing a previously rendered batch selection. */
  function bindingChange(patch: Partial<BindingDraft>): void {
    const panel = live.current.panel; if (panel?.type !== "binding" || live.current.busy) return;
    update({ panel: { ...panel, draft: { ...panel.draft, ...patch } } });
  }
  /** Commits each chosen chat, retaining only failed selections for explicit retry. */
  async function submitBindings(): Promise<void> {
    await act(async () => {
      const panel = live.current.panel; if (panel?.type !== "binding") return;
      const draft = panel.draft, selection = draft.selection, snapshot = live.current.snapshot!;
      if (selection === "") throw new Error("请选择角色卡或群组");
      requireChatSelection(selection, snapshot.cards, snapshot.groups);
      const ids = draft.selected.filter(id => draft.chats.some(chat => chat.id === id && chat.selection !== selection));
      if (ids.length === 0) throw new Error("请选择要绑定的对话");
      const next = { ...draft, chats: draft.chats.map(chat => ({ ...chat })), failures: {} as Record<string, string>, completed: 0, total: ids.length, selected: [...ids] };
      update({ panel: { type: "binding", draft: next } });
      for (const chatId of ids) {
        try {
          const result = await uiRequest({ action: "writeChatBinding", chatId, selection });
          if (result.chatId !== chatId || result.selection !== selection) throw new Error("绑定结果与请求不一致");
          next.chats.find(chat => chat.id === chatId)!.selection = selection;
          next.selected = next.selected.filter(id => id !== chatId);
        } catch (error) { next.failures[chatId] = String(error); }
        next.completed++; update({ panel: { type: "binding", draft: { ...next } } });
      }
      if (next.selected.length === 0) update({ panel: null, notice: "已绑定 " + ids.length + " 条对话" });
      else update({ error: "部分对话未完成绑定，已保留失败选择，可重试。" });
    });
  }
  /** Renders draft controls without mounting an HTML page behind them. */
  function panelBody(panel: ManagementPanel): ComposeNode[] {
    switch (panel.type) {
      case "store": return [ui.field("store-name", "名称", panel.store.name, name => update({ panel: { ...panel, store: { ...panel.store, name } } })), ui.primary("store-save", "保存", () => act(async () => { const current = live.current.panel; if (current?.type !== "store") return; update({ snapshot: await uiRequest({ action: "saveStore", store: current.store, create: current.create }), panel: null }); }))];
      case "delete-store": return [ui.text("删除共享记忆库「" + panel.name + "」？此操作会影响关联角色。"), ui.primary("store-delete-confirm", "确认删除", () => act(async () => update({ snapshot: await uiRequest({ action: "deleteStore", id: panel.id }), panel: null })))];
      case "import": return [...(panel.entity === "card" ? [ui.choose("import-format", "角色格式", panel.format, [{ id: "operit", label: "Operit JSON" }, { id: "tavern", label: "Tavern JSON" }], format => update({ panel: { ...panel, format: format as "operit" | "tavern" } }))] : []),
        ui.text(panel.entity === "card" ? "选择角色卡 JSON 文件，支持 Operit 和 Tavern 格式。" : "选择群组导出的 Operit JSON 文件。"),
        ui.primary("import-submit", "选择 JSON 文件并导入", () => act(async () => { const current = live.current.panel; if (current?.type !== "import") return; const content = await readUiJson(ctx); if (content === null) return; update({ snapshot: await uiRequest(current.entity === "card" ? { action: "importCharacter", format: current.format, content } : { action: "importGroup", content }), panel: null, notice: "导入完成" }); }))];
      case "binding": {
        const draft = panel.draft, snapshot = state.snapshot!;
        const query = draft.query.trim().toLocaleLowerCase();
        const visible = draft.chats.filter(chat => (!draft.unbound || chat.selection === null) && (query === "" || [chat.title, chatBindingLabel(chat.selection, snapshot)].some(text => text.toLocaleLowerCase().includes(query))));
        const selectable = visible.filter(chat => chat.selection !== draft.selection);
        const all = selectable.length > 0 && selectable.every(chat => draft.selected.includes(chat.id));
        return [ui.text("为已有对话指定角色卡或群组", true), ui.text("绑定后，对话将使用所选角色卡或群组继续交流。已有绑定会被替换。"),
          ui.choose("binding-selection", "绑定到角色卡或群组", draft.selection, [...snapshot.cards.map(card => ({ id: "card:" + card.id, label: "角色卡 · " + card.name })), ...snapshot.groups.map(group => ({ id: "group:" + group.id, label: "群组 · " + group.name }))], selection => bindingChange({ selection, selected: draft.selected.filter(id => draft.chats.some(chat => chat.id === id && chat.selection !== selection)), failures: {} })),
          ui.field("binding-query", "搜索对话或当前角色", draft.query, query => bindingChange({ query })), ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 8 }, [ctx.UI.Box({ weight: 1 }, ui.choices("binding-filter", "", draft.unbound ? "unbound" : "all", [{ id: "all", label: "全部对话" }, { id: "unbound", label: "未绑定" }], value => bindingChange({ unbound: value === "unbound" }))),
          ui.button("binding-select-visible", all ? "取消全选结果" : "全选结果", () => { const selected = new Set(draft.selected); for (const chat of selectable) { if (all) selected.delete(chat.id); else selected.add(chat.id); } bindingChange({ selected: [...selected] }); }, draft.selection !== "")]),
          ui.text(state.busy ? `正在绑定 ${draft.completed}/${draft.total}` : `已选择 ${draft.selected.length} 条 · 筛选出 ${visible.length} 条`, false, "binding-status"),
          ...visible.map(chat => ctx.UI.Row({ key: "binding-chat:" + chat.id, fillMaxWidth: true, verticalAlignment: "center", spacing: 8 }, [ctx.UI.Checkbox({ key: "binding-check:" + chat.id, checked: draft.selected.includes(chat.id), enabled: !state.busy && draft.selection !== "" && chat.selection !== draft.selection, onCheckedChange: checked => bindingChange({ selected: checked ? [...new Set([...draft.selected, chat.id])] : draft.selected.filter(id => id !== chat.id) }) }), ctx.UI.Column({ weight: 1, spacing: 4 }, [ui.text(chat.title + (chat.isCurrent ? " · 当前对话" : ""), true), ui.text(chatBindingLabel(chat.selection, snapshot) + ` · ${chat.messageCount} 条消息`), ...(draft.failures[chat.id] ? [ui.text(draft.failures[chat.id])] : [])])])),
          ...(visible.length === 0 ? [ui.text("没有符合条件的对话")] : []), ui.primary("binding-submit", state.busy ? "绑定中…" : draft.selected.length > 0 ? `绑定 ${draft.selected.length} 条对话` : "绑定对话", submitBindings, draft.selection !== "" && draft.selected.length > 0)];
      }
    }
  }
  if (recovery.panel !== null) return recovery.panel;

  const colors = ctx.MaterialTheme.colorScheme;
  const snapshot = state.snapshot;
  const children: ComposeNode[] = [];
  if (state.error !== "") children.push(ctx.UI.Text({ key: "management-error", text: state.error, color: colors.error }));
  if (state.notice !== "") children.push(ui.text(state.notice));
  if (snapshot !== null) {
    if (view === "characters") {
      const q = state.query.trim().toLowerCase();
      const rule = colors.outlineVariant.copy({ alpha: 0.35 });
      const cardBorder = colors.outlineVariant.copy({ alpha: 0.55 });
      const cardFill = colors.surfaceContainerLow.copy({ alpha: 0.86 });
      const activeBorder = colors.primary.copy({ alpha: 0.36 });
      const quickLink = (key: string, label: string, onClick: () => void): ComposeNode =>
        ctx.UI.TextButton(
          { key, height: 36, contentPadding: { horizontal: 2, vertical: 0 }, onClick },
          ctx.UI.Text({ text: label, fontSize: 12.5, fontWeight: "500", color: colors.onSurfaceVariant }),
        );
      const quickSep = (): ComposeNode =>
        ctx.UI.Box({ width: 1, height: 11, modifier: ctx.Modifier.background(rule) });

      children.push(
        ctx.UI.Row({ fillMaxWidth: true, paddingTop: 0, paddingBottom: 10, spacing: 8, verticalAlignment: "center" }, [
          ctx.UI.Row(
            {
              weight: 1,
              height: 40,
              paddingHorizontal: 12,
              spacing: 8,
              verticalAlignment: "center",
              modifier: ctx.Modifier
                .clip({ cornerRadius: 12 })
                .background(cardFill)
                .border(q !== "" ? 1.2 : 1, q !== "" ? colors.primary.copy({ alpha: 0.72 }) : cardBorder, { cornerRadius: 12 }),
            },
            [
              ctx.UI.Icon({ name: "Search", size: 16, tint: q !== "" ? colors.primary : colors.onSurfaceVariant }),
              ctx.UI.TextField({
                key: "character-search-query",
                placeholder: "搜索角色或群组...",
                value: state.query,
                singleLine: true,
                decoration: { borderless: true, isDense: true, contentPadding: { horizontal: 0, vertical: 8 } },
                style: { fontSize: 13.5 },
                weight: 1,
                onValueChange: query => update({ query }),
              }),
              ...(q === "" ? [] : [ui.iconButton("character-search-clear", "清空搜索", "Close", () => update({ query: "" }))]),
            ],
          ),
          ctx.UI.Surface(
            {
              height: 40,
              color: cardFill,
              shape: { cornerRadius: 12 },
              modifier: ctx.Modifier.border(1, cardBorder, { cornerRadius: 12 }),
            },
            ui.menu(
              "add-character-or-group",
              "添加",
              "Add",
              [
                { key: "create-card", label: "新建角色", name: "PersonOutline", action: () => entity({ mode: "create", entity: "card", id: "" }) },
                { key: "create-group", label: "新建群组", name: "GroupOutlined", action: () => entity({ mode: "create", entity: "group", id: "" }) },
                { key: "import-card", label: "导入角色卡", name: "Upload", action: () => update({ panel: { type: "import", entity: "card", format: "operit" } }) },
                { key: "import-group", label: "导入群组", name: "Upload", action: () => update({ panel: { type: "import", entity: "group", format: "operit" } }) },
                { key: "bind-chats", label: "批量绑定对话", name: "ChatBubbleOutline", enabled: snapshot.cards.length + snapshot.groups.length > 0, action: () => bindings("") },
              ],
              false,
              { height: 40, paddingHorizontal: 12, fontSize: 13, color: colors.onSurface },
            ),
          ),
        ]),
      );

      const cardMatches = (c: Card): boolean => {
        if (q === "") return true;
        const memLabel = c.memoryBindingMode === "SHARED" ? "共享记忆" : "独立记忆";
        return c.name.toLowerCase().includes(q) || c.description.toLowerCase().includes(q) || memLabel.includes(q);
      };
      const groupMembersText = (group: Snapshot["groups"][number]): string =>
        group.members.map(member => snapshot.cards.find(card => card.id === member.characterCardId)?.name ?? "已删除角色").join("、");
      const groupMatches = (g: Snapshot["groups"][number]): boolean =>
        q === "" || g.name.toLowerCase().includes(q) || groupMembersText(g).toLowerCase().includes(q);

      const filteredCards = snapshot.cards.filter(cardMatches);
      const filteredGroups = snapshot.groups.filter(groupMatches);
      const activeCard = filteredCards.find(c => "CharacterCard" in snapshot.active && snapshot.active.CharacterCard.id === c.id);
      const activeGroup = filteredGroups.find(g => "CharacterGroup" in snapshot.active && snapshot.active.CharacterGroup.id === g.id);
      const otherCards = filteredCards.filter(c => c.id !== activeCard?.id);
      const otherGroups = filteredGroups.filter(g => g.id !== activeGroup?.id);

      if (q === "" && (activeCard !== undefined || activeGroup !== undefined)) {
        children.push(ctx.UI.Text({ text: "当前使用", fontSize: 12, fontWeight: "600", color: colors.onSurfaceVariant, paddingHorizontal: 2, paddingBottom: 6 }));
        if (activeCard !== undefined) {
          const memText = activeCard.memoryBindingMode === "SHARED" ? "共享记忆" : "独立记忆";
          children.push(
            ctx.UI.Surface(
              {
                key: "card:" + activeCard.id,
                fillMaxWidth: true,
                color: cardFill,
                shape: { cornerRadius: 16 },
                modifier: ctx.Modifier.border(1, activeBorder, { cornerRadius: 16 }),
              },
              ctx.UI.Column({ fillMaxWidth: true, spacing: 0 }, [
                ctx.UI.Row(
                  {
                    key: "card-open:" + activeCard.id,
                    fillMaxWidth: true,
                    paddingHorizontal: 14,
                    paddingVertical: 12,
                    spacing: 12,
                    verticalAlignment: "center",
                    onClick: () => entity({ mode: "edit", entity: "card", id: activeCard.id }),
                  },
                  [
                    activeCard.avatarUri
                      ? ctx.UI.Image({ uri: activeCard.avatarUri, width: 34, height: 34, contentScale: "crop", modifier: ctx.Modifier.clip({ type: "circle" }) })
                      : ctx.UI.Icon({ name: resolveCardIcon(activeCard, true), size: 22, tint: colors.primary }),
                    ctx.UI.Column({ weight: 1, spacing: 2 }, [
                      ctx.UI.Text({ text: activeCard.name, fontSize: 14.5, fontWeight: "600", maxLines: 1, overflow: "ellipsis" }),
                      ctx.UI.Text({ text: `${activeCard.description.trim() || "个人 AI 角色"} · ${memText}`, fontSize: 12, color: colors.onSurfaceVariant, maxLines: 1, overflow: "ellipsis" }),
                    ]),
                    ctx.UI.Row({ spacing: 5, verticalAlignment: "center" }, [
                      ctx.UI.Box({ width: 6, height: 6, modifier: ctx.Modifier.clip({ type: "circle" }).background(colors.primary) }),
                      ctx.UI.Text({ text: "使用中", fontSize: 12, fontWeight: "500", color: colors.primary }),
                    ]),
                  ],
                ),
                ctx.UI.Box({ fillMaxWidth: true, height: 1, paddingHorizontal: 14 }, ctx.UI.Box({ fillMaxSize: true, modifier: ctx.Modifier.background(rule) })),
                ctx.UI.Row({ fillMaxWidth: true, paddingHorizontal: 14, height: 38, spacing: 14, verticalAlignment: "center" }, [
                  quickLink("card-edit:" + activeCard.id, "编辑人设", () => entity({ mode: "edit", entity: "card", id: activeCard.id })),
                  quickSep(),
                  quickLink("card-memory:" + activeCard.id, "记忆图谱", () => act(async () => memory(cardMemoryTarget(activeCard)))),
                  quickSep(),
                  quickLink("card-bind:" + activeCard.id, "绑定对话", () => bindings("card:" + activeCard.id)),
                ]),
              ]),
            ),
            ctx.UI.Spacer({ height: 10 }),
          );
        } else if (activeGroup !== undefined) {
          const memberNames = groupMembersText(activeGroup);
          children.push(
            ctx.UI.Surface(
              {
                key: "group:" + activeGroup.id,
                fillMaxWidth: true,
                color: cardFill,
                shape: { cornerRadius: 16 },
                modifier: ctx.Modifier.border(1, activeBorder, { cornerRadius: 16 }),
              },
              ctx.UI.Column({ fillMaxWidth: true, spacing: 0 }, [
                ctx.UI.Row(
                  {
                    fillMaxWidth: true,
                    paddingHorizontal: 14,
                    paddingVertical: 12,
                    spacing: 12,
                    verticalAlignment: "center",
                    onClick: () => entity({ mode: "edit", entity: "group", id: activeGroup.id }),
                  },
                  [
                    activeGroup.avatarUri
                      ? renderGroupAvatar(ctx, groupPortrait(activeGroup, snapshot.cards), state.defaultAvatar, 34, "management-avatar:" + activeGroup.id)
                      : ctx.UI.Icon({ name: resolveGroupIcon(activeGroup), size: 22, tint: colors.primary }),
                    ctx.UI.Column({ weight: 1, spacing: 2 }, [
                      ctx.UI.Text({ text: activeGroup.name, fontSize: 14.5, fontWeight: "600", maxLines: 1, overflow: "ellipsis" }),
                      ctx.UI.Text({ text: `${activeGroup.members.length} 位成员${memberNames ? " · " + memberNames : ""}`, fontSize: 12, color: colors.onSurfaceVariant, maxLines: 1, overflow: "ellipsis" }),
                    ]),
                    ctx.UI.Row({ spacing: 5, verticalAlignment: "center" }, [
                      ctx.UI.Box({ width: 6, height: 6, modifier: ctx.Modifier.clip({ type: "circle" }).background(colors.primary) }),
                      ctx.UI.Text({ text: "使用中", fontSize: 12, fontWeight: "500", color: colors.primary }),
                    ]),
                  ],
                ),
                ctx.UI.Box({ fillMaxWidth: true, height: 1, paddingHorizontal: 14 }, ctx.UI.Box({ fillMaxSize: true, modifier: ctx.Modifier.background(rule) })),
                ctx.UI.Row({ fillMaxWidth: true, paddingHorizontal: 14, height: 38, spacing: 14, verticalAlignment: "center" }, [
                  quickLink("group-edit:" + activeGroup.id, "编辑群组", () => entity({ mode: "edit", entity: "group", id: activeGroup.id })),
                  quickSep(),
                  quickLink("group-bind:" + activeGroup.id, "绑定对话", () => bindings("group:" + activeGroup.id)),
                ]),
              ]),
            ),
            ctx.UI.Spacer({ height: 10 }),
          );
        }
      }

      const displayCards = q === "" ? otherCards : filteredCards;
      const displayGroups = q === "" ? otherGroups : filteredGroups;

      if (q !== "" && displayCards.length === 0 && displayGroups.length === 0) {
        children.push(ui.note("未找到匹配的角色或群组。"));
      } else {
        if (displayCards.length > 0 || q === "") {
          children.push(ctx.UI.Text({ text: q === "" ? `角色 (${displayCards.length})` : `匹配角色 (${displayCards.length})`, fontSize: 12, fontWeight: "600", color: colors.onSurfaceVariant, paddingHorizontal: 2, paddingBottom: 6 }));
          if (displayCards.length === 0) {
            children.push(ui.note("暂无其他角色，点击右上角添加。"));
          } else {
            children.push(
              ctx.UI.Surface(
                {
                  fillMaxWidth: true,
                  color: cardFill,
                  shape: { cornerRadius: 16 },
                  modifier: ctx.Modifier.border(1, cardBorder, { cornerRadius: 16 }),
                },
                ctx.UI.Column({ fillMaxWidth: true, spacing: 0 }, displayCards.flatMap((card, i) => {
                  const memText = card.memoryBindingMode === "SHARED" ? "共享记忆" : "独立记忆";
                  const isActive = activeCard?.id === card.id;
                  return [
                    ...(i > 0 ? [ctx.UI.Box({ fillMaxWidth: true, height: 1, paddingHorizontal: 14 }, ctx.UI.Box({ fillMaxSize: true, modifier: ctx.Modifier.background(rule) }))] : []),
                    ctx.UI.Row(
                      {
                        key: "card:" + card.id,
                        fillMaxWidth: true,
                        paddingHorizontal: 14,
                        paddingVertical: 11,
                        spacing: 11,
                        verticalAlignment: "center",
                        onClick: () => entity({ mode: "edit", entity: "card", id: card.id }),
                      },
                      [
                        card.avatarUri
                          ? ctx.UI.Image({ uri: card.avatarUri, width: 32, height: 32, contentScale: "crop", modifier: ctx.Modifier.clip({ type: "circle" }) })
                          : ctx.UI.Icon({ name: resolveCardIcon(card), size: 21, tint: colors.onSurfaceVariant }),
                        ctx.UI.Column({ weight: 1, spacing: 2 }, [
                          ctx.UI.Text({ text: card.name, fontSize: 14, fontWeight: "500", maxLines: 1, overflow: "ellipsis" }),
                          ctx.UI.Text({ text: `${card.description.trim() || "点击编辑角色人设"} · ${memText}`, fontSize: 12, color: colors.onSurfaceVariant, maxLines: 1, overflow: "ellipsis" }),
                        ]),
                        ctx.UI.Row({ spacing: 2, verticalAlignment: "center" }, [
                          ...(isActive
                            ? [ctx.UI.Text({ text: "使用中", fontSize: 12, fontWeight: "500", color: colors.primary })]
                            : [ctx.UI.TextButton(
                                { key: "card-activate:" + card.id, height: 30, contentPadding: { horizontal: 4, vertical: 0 }, onClick: () => act(async () => update({ snapshot: await uiRequest({ action: "activate", type: "card", id: card.id }) })) },
                                ctx.UI.Text({ text: "使用", fontSize: 12.5, fontWeight: "500", color: colors.primary }),
                              )]),
                          ctx.UI.Icon({ name: "ChevronRight", size: 17, tint: colors.onSurfaceVariant.copy({ alpha: 0.65 }) }),
                        ]),
                      ],
                    ),
                  ];
                })),
              ),
              ctx.UI.Spacer({ height: 10 }),
            );
          }
        }

        if (displayGroups.length > 0 || q === "") {
          children.push(ctx.UI.Text({ text: q === "" ? `群组 (${displayGroups.length})` : `匹配群组 (${displayGroups.length})`, fontSize: 12, fontWeight: "600", color: colors.onSurfaceVariant, paddingHorizontal: 2, paddingBottom: 6 }));
          if (displayGroups.length === 0) {
            children.push(ui.note("暂无群组，点击右上角新建群组。"));
          } else {
            children.push(
              ctx.UI.Surface(
                {
                  fillMaxWidth: true,
                  color: cardFill,
                  shape: { cornerRadius: 16 },
                  modifier: ctx.Modifier.border(1, cardBorder, { cornerRadius: 16 }),
                },
                ctx.UI.Column({ fillMaxWidth: true, spacing: 0 }, displayGroups.flatMap((group, i) => {
                  const memberNames = groupMembersText(group);
                  const isActive = activeGroup?.id === group.id;
                  return [
                    ...(i > 0 ? [ctx.UI.Box({ fillMaxWidth: true, height: 1, paddingHorizontal: 14 }, ctx.UI.Box({ fillMaxSize: true, modifier: ctx.Modifier.background(rule) }))] : []),
                    ctx.UI.Row(
                      {
                        key: "group:" + group.id,
                        fillMaxWidth: true,
                        paddingHorizontal: 14,
                        paddingVertical: 11,
                        spacing: 11,
                        verticalAlignment: "center",
                        onClick: () => entity({ mode: "edit", entity: "group", id: group.id }),
                      },
                      [
                        group.avatarUri
                          ? renderGroupAvatar(ctx, groupPortrait(group, snapshot.cards), state.defaultAvatar, 32, "management-avatar:" + group.id)
                          : ctx.UI.Icon({ name: resolveGroupIcon(group), size: 21, tint: colors.onSurfaceVariant }),
                        ctx.UI.Column({ weight: 1, spacing: 2 }, [
                          ctx.UI.Text({ text: group.name, fontSize: 14, fontWeight: "500", maxLines: 1, overflow: "ellipsis" }),
                          ctx.UI.Text({ text: `${group.members.length} 位成员${memberNames ? " · " + memberNames : ""}`, fontSize: 12, color: colors.onSurfaceVariant, maxLines: 1, overflow: "ellipsis" }),
                        ]),
                        ctx.UI.Row({ spacing: 2, verticalAlignment: "center" }, [
                          ...(isActive
                            ? [ctx.UI.Text({ text: "使用中", fontSize: 12, fontWeight: "500", color: colors.primary })]
                            : [ctx.UI.TextButton(
                                { key: "group-activate:" + group.id, height: 30, contentPadding: { horizontal: 4, vertical: 0 }, onClick: () => act(async () => update({ snapshot: await uiRequest({ action: "activate", type: "group", id: group.id }) })) },
                                ctx.UI.Text({ text: "使用", fontSize: 12.5, fontWeight: "500", color: colors.primary }),
                              )]),
                          ctx.UI.Icon({ name: "ChevronRight", size: 17, tint: colors.onSurfaceVariant.copy({ alpha: 0.65 }) }),
                        ]),
                      ],
                    ),
                  ];
                })),
              ),
            );
          }
        }
      }
    } else {
      const autoOn = snapshot.memoryPreferences.autoUpdateEnabled;
      const profileOn = snapshot.memoryPreferences.userDescriptionEnabled;
      const memBorder = colors.outlineVariant.copy({ alpha: 0.55 });
      const statBorder = colors.outlineVariant.copy({ alpha: 0.45 });
      children.push(
        ctx.UI.Surface(
          {
            key: "global-memory-section",
            fillMaxWidth: true,
            color: colors.surfaceContainerLow.copy({ alpha: 0.86 }),
            shape: { cornerRadius: 16 },
            modifier: ctx.Modifier.border(1, memBorder, { cornerRadius: 16 }),
          },
          ctx.UI.Column({ fillMaxWidth: true, padding: 14, spacing: 12 }, [
            ctx.UI.Row({ fillMaxWidth: true, spacing: 10, verticalAlignment: "center" }, [
              ctx.UI.Icon({ name: "PsychologyOutlined", size: 22, tint: colors.primary }),
              ctx.UI.Column({ weight: 1, spacing: 2 }, [
                ctx.UI.Text({ text: "记忆自动提取与召回", fontSize: 15, fontWeight: "700" }),
                ctx.UI.Text({ text: "对话中自动沉淀关键事实与偏好", fontSize: 12, color: colors.onSurfaceVariant }),
              ]),
              ctx.UI.Switch({
                key: "memory-preference:autoUpdateEnabled",
                checked: autoOn,
                enabled: !state.busy,
                onCheckedChange: value => act(async () => {
                  const memoryPreferences = await uiRequest({ action: "writeGlobalMemoryPreference", key: "autoUpdateEnabled", value });
                  update({ snapshot: { ...live.current.snapshot!, memoryPreferences } });
                }),
              }),
            ]),
            ctx.UI.Row({ fillMaxWidth: true, spacing: 8 }, [
              ctx.UI.Surface(
                {
                  weight: 1,
                  color: colors.surface.copy({ alpha: 0.72 }),
                  shape: { cornerRadius: 12 },
                  modifier: ctx.Modifier.border(1, statBorder, { cornerRadius: 12 }),
                },
                ctx.UI.Column({ padding: 10, spacing: 2 }, [
                  ctx.UI.Text({ text: String(snapshot.stores.length), fontSize: 16, fontWeight: "700" }),
                  ctx.UI.Text({ text: "共享记忆库", fontSize: 11, color: colors.onSurfaceVariant }),
                ]),
              ),
              ctx.UI.Surface(
                {
                  weight: 1,
                  color: colors.surface.copy({ alpha: 0.72 }),
                  shape: { cornerRadius: 12 },
                  modifier: ctx.Modifier.border(1, statBorder, { cornerRadius: 12 }),
                },
                ctx.UI.Column({ padding: 10, spacing: 2 }, [
                  ctx.UI.Text({ text: String(snapshot.cards.length), fontSize: 16, fontWeight: "700" }),
                  ctx.UI.Text({ text: "角色配置数", fontSize: 11, color: colors.onSurfaceVariant }),
                ]),
              ),
              ctx.UI.Surface(
                {
                  key: "memory-preference:userDescriptionEnabled",
                  weight: 1,
                  color: profileOn ? colors.primary.copy({ alpha: 0.08 }) : colors.surface.copy({ alpha: 0.72 }),
                  shape: { cornerRadius: 12 },
                  modifier: ctx.Modifier.border(1, profileOn ? colors.primary.copy({ alpha: 0.32 }) : statBorder, { cornerRadius: 12 }),
                  onClick: () => act(async () => {
                    const memoryPreferences = await uiRequest({ action: "writeGlobalMemoryPreference", key: "userDescriptionEnabled", value: !profileOn });
                    update({ snapshot: { ...live.current.snapshot!, memoryPreferences } });
                  }),
                },
                ctx.UI.Column({ padding: 10, spacing: 2 }, [
                  ctx.UI.Text({ text: profileOn ? "已开启" : "已关闭", fontSize: 14, fontWeight: "700", color: profileOn ? colors.primary : colors.onSurfaceVariant }),
                  ctx.UI.Text({ text: "用户资料注入", fontSize: 11, color: colors.onSurfaceVariant }),
                ]),
              ),
            ]),
          ]),
        ),
      );

      /** Keeps graph, USER.md and settings accessible without cluttering rows. */
      function ownerActions(target: MemoryTarget, scope = ""): ComposeNode[] {
        if (!snapshot!.memoryOwnerKeys.includes(target.ownerKey)) return [ui.sectionAction("library-create:" + target.ownerKey + scope, "初始化", "Add", () => act(async () => update({ snapshot: await uiRequest({ action: "createMemoryLibrary", ownerKey: target.ownerKey }) })))];
        return [
          ui.sectionAction("library-open:" + target.ownerKey + scope, "图谱", "", () => memory(target)),
          ui.sectionAction("library-user:" + target.ownerKey + scope, "资料", "", () => memory(target, "profile")),
          ui.sectionAction("library-settings:" + target.ownerKey + scope, "设置", "", () => memory(target, "settings")),
        ];
      }

      const stores = snapshot.stores.map(store => {
        const boundCount = snapshot.cards.filter(card => card.memoryBindingMode === "SHARED" && card.sharedMemoryId === store.id).length;
        return ui.tile(
          "store:" + store.id,
          store.name,
          `${boundCount} 个角色共享使用`,
          [],
          [
            ...ownerActions({ ownerKey: "shared:" + store.id, name: store.name }),
            ui.sectionAction("store-edit:" + store.id, "编辑", "", () => update({ panel: { type: "store", create: false, store: { id: store.id, name: store.name } } })),
            ui.sectionAction("store-delete:" + store.id, "删除", "", () => update({ panel: { type: "delete-store", id: store.id, name: store.name } })),
          ],
          false,
          () => memory({ ownerKey: "shared:" + store.id, name: store.name }),
          null,
          "HubOutlined",
        );
      });
      children.push(ui.section("shared-memory-section", `共享记忆库 (${snapshot.stores.length})`, "HubOutlined", [ui.sectionAction("create-store", "+ 新建记忆库", "Add", () => update({ panel: { type: "store", create: true, store: { id: "", name: "" } } }))], stores.length === 0 ? [ui.note("当前还没有共享记忆库，创建后可被多个角色卡挂载共享。")] : stores, false));

      const cards = snapshot.cards.map(card => {
        const missing = card.memoryBindingMode === "SHARED" && !snapshot.stores.some(store => store.id === card.sharedMemoryId);
        const target = missing ? null : cardMemoryTarget(card);
        const active = "CharacterCard" in snapshot.active && snapshot.active.CharacterCard.id === card.id;
        return ui.tile(
          "memory-card:" + card.id,
          card.name,
          missing ? "需要重新绑定记忆库" : card.memoryBindingMode === "SHARED" ? "已绑定共享记忆" : "角色独立记忆",
          [],
          target === null
            ? [ui.sectionAction("memory-rebind:" + card.id, "重新绑定", "EditOutlined", () => entity({ mode: "edit", entity: "card", id: card.id }))]
            : ownerActions(target, card.memoryBindingMode === "SHARED" ? ":card:" + card.id : ""),
          active,
          target === null ? undefined : () => memory(target),
          card.avatarUri,
          resolveCardIcon(card, active),
        );
      });
      children.push(ui.section("character-memory-section", `角色专属记忆 (${snapshot.cards.length})`, "SmartToyOutlined", [], cards, false));
    }
  } else children.push(ui.text(state.busy ? "正在读取…" : "尚未读取成功，请重试"));
  const overlays: ComposeNode[] = [];
  if (state.panel !== null) {
    const panel = state.panel, fields = panelBody(panel), submit = fields.pop()!;
    const close = (): void => { if (!live.current.busy) update({ panel: null, error: "" }); };
    const title = panel.type === "binding" ? "批量绑定对话" : panel.type === "import" ? panel.entity === "card" ? "导入角色卡" : "导入群组" : panel.type === "delete-store" ? "删除共享记忆库" : panel.create ? "创建共享记忆库" : "编辑共享记忆库";
    const messages = state.error === "" ? [] : [ctx.UI.Text({ text: state.error, color: ctx.MaterialTheme.colorScheme.error })];
    const body = panel.type === "binding" ? ctx.UI.Column({ fillMaxSize: true }, [
      ctx.UI.Column({ fillMaxWidth: true, paddingHorizontal: 18, spacing: 6 }, fields.filter(node => !String(node.props?.key ?? "").startsWith("binding-chat:") && node.props?.key !== "binding-status")),
      ui.list("binding-chat-list", [...messages, ...fields.filter(node => String(node.props?.key ?? "").startsWith("binding-chat:"))]),
    ]) : ui.list("management-form", [...messages, ...fields]);
    const cancel = ui.button("management-back", "取消", close);
    const status = fields.find(node => node.props?.key === "binding-status");
    const footer = panel.type !== "binding" ? [cancel, submit] : [ui.size.width <= 600
      ? ctx.UI.Column({ fillMaxWidth: true, spacing: 8 }, [status!, ctx.UI.Row({ fillMaxWidth: true, horizontalArrangement: "end", verticalAlignment: "center", spacing: 8 }, [cancel, submit])])
      : ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 8 }, [ctx.UI.Box({ weight: 1 }, status!), cancel, submit])];
    overlays.push(ui.dialog("management-dialog", title, body, footer, close, panel.type === "binding" || panel.type === "import" ? "large" : "compact"));
  }
  if (state.memory !== null) {
    const workspace = renderMemoryWorkspace(ctx, state.memory, () => update({ memory: null }), "management-memory:" + state.navigation);
    if (state.memory.initial === "browse") return ctx.UI.Box({ key: "management-memory-page", fillMaxSize: true, modifier: ui.measure }, workspace);
    overlays.push(workspace);
  }
  if (managed !== null) overlays.push(renderManagedEntityScreen(ctx, managed, finishEntity));
  return ctx.UI.Box({ key: "management-root", fillMaxSize: true, modifier: ui.measure, onLoad: load }, [ctx.UI.Column({ fillMaxSize: true }, [ctx.UI.LazyColumn({ key: "management-list", weight: 1, fillMaxWidth: true, paddingHorizontal: 12, paddingTop: 6, paddingBottom: 14 }, children)]), ...overlays]);
}
