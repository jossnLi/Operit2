import type { ComposeDslContext, ComposeNode } from "../../../../types/compose-dsl";
import type { Memory, MemoryGraphResult, MemoryLink, MemorySearchDebug } from "./model";
import { nativeUi, readUiJson, uiNumber, uiRequest, uiState } from "./ui-controls";
import { renderMemoryGraph } from "./ui-memory-graph";
import { renderMemorySettings } from "./ui-memory-settings";

export interface MemoryTarget { ownerKey: string; name: string; initial?: "browse" | "profile" | "settings" }
interface MemoryDraft { originalTitle: string | null; title: string; content: string; contentType: string; source: string; credibility: string; importance: string; folderPath: string; tags: string }
interface LinkDraft { id: string | null; sourceTitle: string; targetTitle: string; linkType: string; weight: string; description: string }
type MemoryPanel = { type: "memory"; draft: MemoryDraft } | { type: "link"; draft: LinkDraft }
  | { type: "profile"; content: string; loaded: boolean }
  | { type: "import"; strategy: "SKIP" | "UPDATE" | "CREATE_NEW"; content: string }
  | { type: "export"; content: string; name: string }
  | { type: "delete-memory"; title: string } | { type: "delete-link"; id: string }  | { type: "settings" };
interface WorkspaceState { data: MemoryGraphResult | null; panel: MemoryPanel | null; busy: boolean; error: string; notice: string; query: string; appliedQuery: string; searchIds: string[] | null; folder: string; page: number; searchResult: MemorySearchDebug | null; selected: string | null; selectedEdge: string | null; linkSource: string | null; linking: boolean; panelSequence: number; viewMode: "list" | "graph" }

export const MEMORY_GRAPH_PAGE_SIZE = 200;
export const MEMORY_GRAPH_EDGE_LIMIT = 1000;

/** Preserves retrieval rank and shows exactly the nodes admitted by both filters. */
export function filteredMemoryGraph(data: MemoryGraphResult, folder: string, searchIds: readonly string[] | null): MemoryGraphResult {
  const byId = new Map(data.items.map(item => [item.uuid, item]));
  const ordered = searchIds === null ? data.items : searchIds.flatMap(id => { const item = byId.get(id); return item ? [item] : []; });
  const items = ordered.filter(item => folder === "*" || (item.folderPath ?? "") === folder);
  const ids = new Set(items.map(item => item.uuid));
  return { items, graph: { nodes: data.graph.nodes.filter(node => ids.has(node.id)), edges: data.graph.edges.filter(edge => ids.has(edge.sourceId) && ids.has(edge.targetId)) } };
}

/** Bounds native serialization, label measurement and SVG size for large libraries. */
export function memoryGraphPage(data: MemoryGraphResult, page: number): MemoryGraphResult {
  const items = data.items.slice(page * MEMORY_GRAPH_PAGE_SIZE, (page + 1) * MEMORY_GRAPH_PAGE_SIZE);
  const ids = new Set(items.map(item => item.uuid));
  return { items, graph: { nodes: data.graph.nodes.filter(node => ids.has(node.id)), edges: data.graph.edges.filter(edge => ids.has(edge.sourceId) && ids.has(edge.targetId)).slice(0, MEMORY_GRAPH_EDGE_LIMIT) } };
}

/** Provides native memory browsing, editing and tools with an optional read-only web canvas. */
export function renderMemoryWorkspace(ctx: ComposeDslContext, target: MemoryTarget, close: () => void, instance: string): ComposeNode {
  const key = instance + ":" + target.ownerKey;
  const { state, live, update } = uiState<WorkspaceState>(ctx, key, { data: null, panel: target.initial === "settings" ? { type: "settings" } : target.initial === "profile" ? { type: "profile", content: "", loaded: false } : null, busy: false, error: "", notice: "", query: "", appliedQuery: "", searchIds: null, folder: "*", page: 0, searchResult: null, selected: null, selectedEdge: null, linkSource: null, linking: false, panelSequence: 0, viewMode: "list" });
  const ui = nativeUi(ctx, !state.busy), ownerKey = target.ownerKey;
  const alive = ctx.useRef(key + ":alive", true);
  ctx.useEffect(key + ":lifetime", () => { alive.current = true; return () => { alive.current = false; }; }, []);
  /** Serializes operations and ignores completion after this owner has left the composition. */
  async function act(operation: () => Promise<void>): Promise<void> {
    if (live.current.busy || !alive.current) return;
    update({ busy: true, error: "", notice: "" });
    try { await operation(); } catch (error) { if (alive.current) update({ error: String(error) }); }
    finally { if (alive.current) update({ busy: false }); }
  }
  /** Opens a fresh native panel and removes the graph WebView from the tree. */
  function open(panel: MemoryPanel): void { update({ panel, panelSequence: live.current.panelSequence + 1, error: "" }); }
  /** Returns to the existing browse filters without reconstructing service state. */
  function back(): void { if (live.current.busy) return; if (target.initial !== undefined && target.initial !== "browse" && live.current.data === null) close(); else update({ panel: null, error: "" }); }
  /** Refreshes the complete graph, clearing any obsolete selection or search projection. */
  async function refresh(): Promise<void> {
    const data = await uiRequest({ action: "graph", ownerKey });
    if (alive.current) update({ data, page: 0, searchResult: null, searchIds: null, query: "", appliedQuery: "", selected: null, selectedEdge: null, linkSource: null });
  }
  /** Loads profile content before it can be written, never saving an unread empty draft. */
  async function profile(): Promise<void> {
    open({ type: "profile", content: "", loaded: false });
    await act(async () => { const result = await uiRequest({ action: "readUser", ownerKey }); if (alive.current) update({ panel: { type: "profile", content: result.content, loaded: true } }); });
  }
  /** Loads the canonical owner once when entering this workspace. */
  async function load(): Promise<void> { if (target.initial === "profile") { await profile(); return; } if (target.initial === "settings" || live.current.data !== null) return; await act(refresh); }
  /** Builds a memory draft without changing the original record until explicit save. */
  function editMemory(item: Memory | null): void {
    open({ type: "memory", draft: item === null ? { originalTitle: null, title: "", content: "", contentType: "text/plain", source: "manual", credibility: "0.5", importance: "0.5", folderPath: live.current.folder === "*" ? "" : live.current.folder, tags: "" } : { originalTitle: item.title, title: item.title, content: item.content, contentType: item.contentType, source: item.source, credibility: String(item.credibility), importance: String(item.importance), folderPath: item.folderPath ?? "", tags: item.tags.map(tag => tag.name).join(",") } });
  }
  /** Stages a new relationship between explicitly selected memories. */
  function newLink(sourceTitle = "", targetTitle = ""): void { open({ type: "link", draft: { id: null, sourceTitle, targetTitle, linkType: "related", weight: "1", description: "" } }); }
  /** Resolves an existing relationship through its full domain record. */
  async function editLink(id: string): Promise<void> {
    await act(async () => {
      const link: MemoryLink = await uiRequest({ action: "readMemoryLink", ownerKey, linkId: id });
      if (!alive.current) return;
      const source = live.current.data?.items.find(item => item.id === link.sourceMemoryId), destination = live.current.data?.items.find(item => item.id === link.targetMemoryId);
      if (source === undefined || destination === undefined) throw new Error("记忆关系端点不存在");
      open({ type: "link", draft: { id, sourceTitle: source.title, targetTitle: destination.title, linkType: link.type_, weight: String(link.weight), description: link.description } });
    });
  }
  /** Handles graph or list selections locally; two-node linking opens a native form. */
  function select(kind: "memory" | "edge", id: string): void {
    if (live.current.busy || live.current.panel !== null) return;
    if (kind === "edge") { update({ selected: null, selectedEdge: id }); return; }
    if (!live.current.linking) { update({ selected: id, selectedEdge: null }); return; }
    const first = live.current.linkSource;
    if (first === null) { update({ linkSource: id }); return; }
    if (first === id) return;
    const source = live.current.data?.items.find(item => item.uuid === first), destination = live.current.data?.items.find(item => item.uuid === id);
    if (source === undefined || destination === undefined) throw new Error("记忆节点不存在");
    newLink(source.title, destination.title);
  }
  /** Updates a memory draft from its current state rather than a stale field closure. */
  function memoryChange(patch: Partial<MemoryDraft>): void { const panel = live.current.panel; if (!live.current.busy && panel?.type === "memory") update({ panel: { ...panel, draft: { ...panel.draft, ...patch } } }); }
  /** Updates a relationship draft without changing its fixed persisted endpoints. */
  function linkChange(patch: Partial<LinkDraft>): void { const panel = live.current.panel; if (!live.current.busy && panel?.type === "link") update({ panel: { ...panel, draft: { ...panel.draft, ...patch } } }); }
  /** Commits one native draft through the same validated service used by tools. */
  async function saveMemory(): Promise<void> {
    await act(async () => { const panel = live.current.panel; if (panel?.type !== "memory") return; const draft = panel.draft;
      const data = await uiRequest({ action: "saveMemory", ownerKey, ...draft, credibility: uiNumber(draft.credibility, "可信度", 0, 1), importance: uiNumber(draft.importance, "重要性", 0, 1) });
      if (alive.current) update({ data, panel: null, page: 0, searchResult: null, searchIds: null, query: "", appliedQuery: "", selected: null, notice: "记忆已保存" });
    });
  }
  /** Commits a complete relationship and preserves service-assigned identities. */
  async function saveLink(): Promise<void> {
    await act(async () => { const panel = live.current.panel; if (panel?.type !== "link") return; const draft = panel.draft, weight = uiNumber(draft.weight, "关系强度", 0, 1);
      if (draft.linkType.trim() === "" || draft.sourceTitle === "" || draft.targetTitle === "" || draft.sourceTitle === draft.targetTitle) throw new Error("请选择两条不同记忆并填写关系类型");
      const data = await uiRequest(draft.id === null ? { action: "createLink", ownerKey, sourceTitle: draft.sourceTitle, targetTitle: draft.targetTitle, linkType: draft.linkType, weight, description: draft.description } : { action: "updateLink", ownerKey, linkId: draft.id, linkType: draft.linkType, weight, description: draft.description });
      if (alive.current) update({ data, panel: null, selectedEdge: null, linkSource: null, linking: false, notice: "关系已保存" });
    });
  }
  /** Renders all mutation and transfer forms using native fields. */
  function panelBody(panel: Exclude<MemoryPanel, { type: "settings" }>): ComposeNode[] {
    switch (panel.type) {
      case "memory": {
        const draft = panel.draft;
        return [ui.text(draft.originalTitle === null ? "创建记忆" : "编辑记忆", true), ui.field("memory-title", "标题 *", draft.title, title => memoryChange({ title })), ui.field("memory-content", "内容", draft.content, content => memoryChange({ content }), 8),
          ui.field("memory-content-type", "内容类型", draft.contentType, contentType => memoryChange({ contentType })), ui.field("memory-source", "来源", draft.source, source => memoryChange({ source })), ui.score("memory-credibility", "可信度", draft.credibility, credibility => memoryChange({ credibility })), ui.score("memory-importance", "重要性", draft.importance, importance => memoryChange({ importance })), ui.field("memory-folder", "文件夹", draft.folderPath, folderPath => memoryChange({ folderPath })), ui.field("memory-tags", "标签（逗号分隔）", draft.tags, tags => memoryChange({ tags })), ui.primary("memory-save", "保存", saveMemory)];
      }
      case "link": {
        const draft = panel.draft, options = (state.data?.items ?? []).map(item => ({ id: item.title, label: item.title }));
        return [ui.text(draft.id === null ? "创建记忆关系" : "编辑记忆关系", true), ...(draft.id === null ? [ui.choose("link-source", "源记忆", draft.sourceTitle, options, sourceTitle => linkChange({ sourceTitle })), ui.choose("link-target", "目标记忆", draft.targetTitle, options, targetTitle => linkChange({ targetTitle }))] : [ui.text(draft.sourceTitle + " → " + draft.targetTitle)]), ui.field("link-type", "关系类型", draft.linkType, linkType => linkChange({ linkType })), ui.field("link-weight", "强度（0–1）", draft.weight, weight => linkChange({ weight })), ui.field("link-description", "描述", draft.description, description => linkChange({ description }), 3), ui.primary("link-save", "保存", saveLink)];
      }
      case "profile": return [ui.text("用户资料 · USER.md", true), ...(panel.loaded ? [ui.primary("memory-profile-save", "保存", () => act(async () => { const current = live.current.panel; if (current?.type !== "profile" || !current.loaded) throw new Error("用户资料尚未读取成功"); await uiRequest({ action: "writeUser", ownerKey, content: current.content }); if (alive.current) { if (live.current.data === null) close(); else update({ panel: null, notice: "用户资料已保存" }); } }))] : [ui.text(state.busy ? "正在读取用户资料…" : "用户资料读取失败"), ui.button("memory-profile-retry", "重试", profile)])];
      case "import": return [ui.text("导入记忆 JSON", true), ui.choose("memory-import-strategy", "相同 UUID 记忆处理", panel.strategy, [{ id: "SKIP", label: "跳过" }, { id: "UPDATE", label: "更新" }, { id: "CREATE_NEW", label: "创建新记忆" }], strategy => update({ panel: { ...panel, strategy: strategy as "SKIP" | "UPDATE" | "CREATE_NEW" } })), ui.text("选择记忆库导出的 JSON 备份文件，导入完整记忆、关系、文档分块及 USER.md。导入前建议先导出备份；只修改当前记忆库。"), ui.primary("memory-import-submit", "选择 JSON 文件并导入", () => act(async () => { const current = live.current.panel; if (current?.type !== "import") return; const content = await readUiJson(ctx); if (content === null) return; const result = await uiRequest({ action: "importMemory", ownerKey, content, strategy: current.strategy }); await refresh(); if (alive.current) update({ panel: null, notice: `新增 ${result.result.newMemories} · 更新 ${result.result.updatedMemories} · 跳过 ${result.result.skippedMemories} · 关系 ${result.result.newLinks}` }); }))];
      case "export": return [ui.text("导出 JSON", true), ctx.UI.TextField({ key: "memory-export-content", label: "JSON 内容", value: panel.content, readOnly: true, onValueChange: () => {}, fillMaxWidth: true, minLines: 16, maxLines: 24 }), ui.text("包含当前记忆库的完整记录与 USER.md。点击保存文件选择保存位置。"), ui.primary("memory-export-save", "保存文件", () => act(async () => { const current = live.current.panel; if (current?.type !== "export") return; const result = await ctx.saveFile({ suggestedName: current.name, content: current.content, mimeType: "application/json", extensions: ["json"] }); if (!result.cancelled && alive.current) update({ panel: null, notice: "文件已导出" }); }))];
      case "delete-memory": return [ui.text("确定删除记忆「" + panel.title + "」及关联关系？"), ui.primary("memory-delete-confirm", "确认删除", () => act(async () => { const data = await uiRequest({ action: "deleteMemory", ownerKey, title: panel.title }); if (alive.current) update({ data, panel: null, selected: null, selectedEdge: null, page: 0, searchResult: null, searchIds: null, notice: "记忆已删除" }); }))];
      case "delete-link": return [ui.text("确定删除这条记忆关系？"), ui.primary("link-delete-confirm", "确认删除", () => act(async () => { const data = await uiRequest({ action: "deleteLink", ownerKey, linkId: panel.id }); if (alive.current) update({ data, panel: null, selectedEdge: null, notice: "关系已删除" }); }))];

    }
  }
  /** Executes search with native controls and the production retrieval service. */
  async function search(): Promise<void> {
    await act(async () => { const query = live.current.query.trim(); const result = query === "" ? null : await uiRequest({ action: "previewMemorySearch", ownerKey, query, folderPath: live.current.folder === "*" ? null : live.current.folder }); if (alive.current) update({ searchResult: result, searchIds: result?.candidates.map(hit => hit.memory.uuid) ?? null, appliedQuery: query, page: 0, selected: null, selectedEdge: null, linkSource: null }); });
  }
  const messages: ComposeNode[] = [];
  if (state.error !== "") messages.push(ctx.UI.Text({ key: "memory-workspace-error", text: state.error, color: ctx.MaterialTheme.colorScheme.error }));
  if (state.notice !== "") messages.push(ui.text(state.notice));
  const layers: ComposeNode[] = [];
  const direct = target.initial !== undefined && target.initial !== "browse" && state.data === null;
  if (!direct) {
    const data = state.data;
    const filtered = ctx.useMemo(key + ":filtered", () => data === null ? null : filteredMemoryGraph(data, state.folder, state.searchIds), [data, state.folder, state.searchIds]);
    const page = Math.min(state.page, Math.max(0, Math.ceil((filtered?.items.length ?? 0) / MEMORY_GRAPH_PAGE_SIZE) - 1));
    const projection = ctx.useMemo(key + ":page", () => filtered === null ? null : memoryGraphPage(filtered, page), [filtered, page]);
    const selected = data?.items.find(item => item.uuid === state.selected), edge = data?.graph.edges.find(item => item.id === state.selectedEdge);
    const colors = ctx.MaterialTheme.colorScheme;
    const floatingHeader = ctx.UI.Surface(
      {
        key: "memory-floating-header",
        fillMaxWidth: true,
        color: colors.surfaceContainerHigh.copy({ alpha: 0.96 }),
        shape: { cornerRadius: 999 },
        shadowElevation: 6,
        modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.7 }), { cornerRadius: 999 }),
      },
      ctx.UI.Row(
        { fillMaxWidth: true, paddingHorizontal: 10, paddingVertical: 4, spacing: 6, verticalAlignment: "center" },
        [
          ui.iconButton("memory-workspace-back", "关闭", "ArrowBack", close),
          ctx.UI.Text({ text: target.name, fontSize: 15.5, fontWeight: "700", maxLines: 1, overflow: "ellipsis", weight: 1 }),
          ui.menu("memory-more", "更多操作", "MoreHoriz", [
            { key: "memory-settings-open", label: "记忆设置", name: "Tune", action: () => open({ type: "settings" }) },
            { key: "memory-user-profile", label: "用户资料 (USER.md)", name: "PersonOutline", action: () => open({ type: "profile", content: "", loaded: false }) },
            { key: "memory-link-toggle", label: state.linking ? "退出链接模式" : "建立记忆链接", name: "HubOutlined", enabled: data !== null && data.items.length > 1, action: () => update({ linking: !live.current.linking, linkSource: null }) },
            { key: "memory-refresh", label: "刷新", name: "Refresh", enabled: data !== null, action: () => act(refresh) },
            { key: "memory-import", label: "导入记忆 JSON", name: "Upload", enabled: data !== null, action: () => open({ type: "import", strategy: "SKIP", content: "" }) },
            { key: "memory-export", label: "导出记忆 JSON", name: "Download", enabled: data !== null, action: () => act(async () => { const result = await uiRequest({ action: "exportMemory", ownerKey }); if (alive.current) open({ type: "export", name: "memory-backup.json", content: result.content }); }) },
          ], true),
        ],
      ),
    );
    let body: ComposeNode;
    if (data === null || projection === null) {
      body = ctx.UI.Box(
        { fillMaxSize: true, paddingTop: 64 },
        ui.list("memory-loading", [...messages, ui.text(state.busy ? "正在读取记忆库…" : "记忆库未加载成功，未开放写入。"), ui.button("memory-load-retry", "重试", () => act(refresh))]),
      );
    } else {
      const folders = ctx.useMemo(key + ":folders", () => [...new Set(["", ...data.items.map(item => item.folderPath ?? "")])].sort(), [data]);
      const viewTabs = ctx.UI.Box(
        { fillMaxWidth: true, paddingHorizontal: 16, paddingTop: 64, paddingBottom: 10 },
        ui.segmented("memory-view-tabs", [
          { id: "list", label: "列表", icon: "FormatListBulleted" },
          { id: "graph", label: "图谱", icon: "HubOutlined" },
        ], state.viewMode, viewMode => update({ viewMode: viewMode as "list" | "graph" })),
      );
      const total = filtered!.items.length, pages = Math.max(1, Math.ceil(total / MEMORY_GRAPH_PAGE_SIZE));
      function changePage(next: number): void { update({ page: next, selected: null, selectedEdge: null, linkSource: null }); }
      const scores = new Map(state.searchResult?.candidates.map(hit => [hit.memory.uuid, hit]) ?? []);

      if (state.viewMode === "list") {
        const filters = ctx.UI.Column({ fillMaxWidth: true, paddingHorizontal: 16, paddingBottom: 10, spacing: 10 }, [
          ctx.UI.Row(
            {
              fillMaxWidth: true,
              height: 40,
              paddingHorizontal: 10,
              verticalAlignment: "center",
              spacing: 6,
              modifier: ctx.Modifier.clip({ cornerRadius: 12 }).background(colors.surfaceContainerLow).border(1, colors.outlineVariant.copy({ alpha: 0.65 }), { cornerRadius: 12 }),
            },
            [
              ctx.UI.Icon({ name: "Search", size: 16, tint: colors.onSurfaceVariant }),
              ctx.UI.TextField({
                key: "memory-search-query",
                placeholder: "输入语义词模拟检索记忆...",
                decoration: { borderless: true, isDense: true, contentPadding: { horizontal: 2, vertical: 8 } },
                style: { fontSize: 13 },
                value: state.query,
                readOnly: state.busy,
                singleLine: true,
                imeAction: "search",
                weight: 1,
                onValueChange: query => update({ query }),
                onSubmitted: query => { if (live.current.busy) return; update({ query }); return search(); },
              }),
              ...(state.query === "" ? [] : [ui.iconButton("memory-search-clear", "清除搜索", "Close", () => update({ query: "", appliedQuery: "", searchIds: null, searchResult: null, page: 0, selected: null, selectedEdge: null, linkSource: null }))]),
              ui.sectionAction("memory-search", "检索", "", search),
            ],
          ),
          ctx.UI.FlowRow({ fillMaxWidth: true, spacing: 8, runSpacing: 6 }, [
            { id: "*", label: `全部 (${data.items.length})` },
            ...folders.map(folder => ({ id: folder, label: folder === "" ? "根目录" : folder })),
          ].map(f => ctx.UI.Surface(
            {
              key: "memory-folder-chip:" + (f.id === "" ? "root" : f.id),
              color: state.folder === f.id ? colors.primary : colors.surfaceContainerHigh,
              shape: { cornerRadius: 999 },
              onClick: () => {
                update({ folder: f.id, page: 0, selected: null, selectedEdge: null, linkSource: null });
                if (live.current.appliedQuery !== "") void search();
              },
            },
            ctx.UI.Text({
              text: f.label,
              fontSize: 12,
              fontWeight: "600",
              color: state.folder === f.id ? colors.onPrimary : colors.onSurfaceVariant,
              paddingHorizontal: 12,
              paddingVertical: 5,
            }),
          ))),
          ...(state.searchResult ? [ctx.UI.Text({ text: `模拟聊天检索 · 阈值 ${state.searchResult.relevanceThreshold} · 命中 ${total} 条`, fontSize: 12, color: colors.primary })] : []),
          ...(state.linking ? [ui.text(state.linkSource === null ? "选择两条记忆以建立链接 · 请选择源记忆" : "请选择目标记忆")] : []),
          ...(state.panel === null ? messages : []),
        ]);

        const listNodes: ComposeNode[] = [];
        if (selected !== undefined) {
          listNodes.push(
            ctx.UI.Surface(
              {
                fillMaxWidth: true,
                color: colors.surfaceContainerLow,
                shape: { cornerRadius: 16 },
                modifier: ctx.Modifier.border(1.5, colors.primary, { cornerRadius: 16 }),
              },
              ctx.UI.Column({ fillMaxWidth: true, padding: 14, spacing: 6 }, [
                ctx.UI.Text({ text: "当前选中 · " + selected.title, fontSize: 14.5, fontWeight: "700" }),
                ctx.UI.Text({ text: selected.content, fontSize: 12.5, color: colors.onSurfaceVariant }),
                ui.actions([
                  ui.button("memory-edit-selected", "编辑", () => editMemory(selected)),
                  ui.button("memory-delete-selected", "删除", () => open({ type: "delete-memory", title: selected.title })),
                ]),
                ...data.graph.edges
                  .filter(item => item.sourceId === selected.uuid || item.targetId === selected.uuid)
                  .map(relation => ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center" }, [
                    ctx.UI.Text({ text: `${relation.label ?? ""} · ${relation.weight.toFixed(2)}`, fontSize: 12, color: colors.onSurfaceVariant, weight: 1 }),
                    ui.iconButton("link-delete:" + relation.id, "删除关系", "DeleteOutline", () => open({ type: "delete-link", id: relation.id })),
                  ])),
              ]),
            ),
          );
        }

        for (const [index, item] of projection.items.entries()) {
          const hit = scores.get(item.uuid);
          const relCount = data.graph.edges.filter(e => e.sourceId === item.uuid || e.targetId === item.uuid).length;
          const isSelected = selected?.uuid === item.uuid;
          listNodes.push(
            ctx.UI.Surface(
              {
                key: "memory-select:" + item.uuid,
                fillMaxWidth: true,
                color: colors.surfaceContainerLow,
                shape: { cornerRadius: 16 },
                modifier: ctx.Modifier.border(isSelected ? 1.5 : 1, isSelected ? colors.primary : colors.outlineVariant.copy({ alpha: 0.6 }), { cornerRadius: 16 }),
                onClick: () => select("memory", item.uuid),
              },
              ctx.UI.Column({ fillMaxWidth: true, padding: 14, spacing: 6 }, [
                ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 8 }, [
                  ctx.UI.Icon({ name: isSelected ? "CheckCircle" : (item.source === "manual" ? "EditOutlined" : "AutoAwesome"), size: 17, tint: isSelected ? colors.primary : colors.primary }),
                  ctx.UI.Text({ text: (hit ? `${index + 1}. ` : "") + item.title, fontSize: 14.5, fontWeight: "700", weight: 1, maxLines: 1, overflow: "ellipsis" }),
                  ctx.UI.Surface(
                    { color: colors.primary.copy({ alpha: 0.1 }), shape: { cornerRadius: 999 } },
                    ctx.UI.Text({
                      text: hit ? `相关性 ${hit.score.toFixed(2)}` : `${relCount} 条关联`,
                      fontSize: 11,
                      fontWeight: "600",
                      color: colors.primary,
                      paddingHorizontal: 8,
                      paddingVertical: 2,
                    }),
                  ),
                ]),
                ctx.UI.Text({ text: item.content.slice(0, 160), fontSize: 12.5, color: colors.onSurfaceVariant, maxLines: 2, overflow: "ellipsis", lineHeight: 1.45 }),
                ctx.UI.Text({
                  text: `${item.folderPath || "根目录"} · ${item.source === "manual" ? "手动记录" : item.source} · 重要度 ${item.importance.toFixed(2)}`,
                  fontSize: 11,
                  color: colors.onSurfaceVariant.copy({ alpha: 0.72 }),
                }),
              ]),
            ),
          );
        }

        if (pages > 1) {
          listNodes.push(
            ctx.UI.Row({ fillMaxWidth: true, horizontalArrangement: "center", verticalAlignment: "center", spacing: 8 }, [
              ui.button("memory-page-previous", "上一页", () => changePage(page - 1), page > 0),
              ui.text(`${page + 1}/${pages}`),
              ui.button("memory-page-next", "下一页", () => changePage(page + 1), page + 1 < pages),
            ]),
          );
        }

        body = ctx.UI.Box({ fillMaxSize: true }, [
          ctx.UI.Column({ fillMaxSize: true }, [
            viewTabs,
            filters,
            ...(state.busy ? [ctx.UI.LinearProgressIndicator({ fillMaxWidth: true })] : []),
            ui.list("memory-inspector-list", [...listNodes, ...(listNodes.length === 0 ? [ui.note(state.searchResult ? "没有达到聊天检索阈值的记忆" : "暂无匹配的记忆，点击右下角 + 记一条")] : [])]),
          ]),
          ctx.UI.Box(
            { modifier: ctx.Modifier.align("bottomEnd"), padding: 18 },
            ctx.UI.FloatingActionButton({ key: "memory-create", shape: { cornerRadius: 999 }, icon: "Add", text: "记一条", onClick: () => editMemory(null) }),
          ),
        ]);
      } else {
        const canvas = ctx.UI.Box(
          { key: "memory-canvas", weight: 1, fillMaxWidth: true, paddingHorizontal: 16 },
          ctx.UI.Surface(
            {
              fillMaxSize: true,
              color: colors.surfaceContainerLow,
              shape: { cornerRadius: 18 },
              modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.65 }), { cornerRadius: 18 }),
            },
            [
              ...(state.panel === null ? [renderMemoryGraph(ctx, key + ":canvas", { data: projection, selected: state.linkSource ?? state.selected, selectedEdge: state.selectedEdge, theme: ctx.Theme.getCurrent() }, select, error => update({ error }))] : []),
            ],
          ),
        );
        const inspectorCard = ctx.UI.Surface(
          {
            key: "memory-inspector",
            fillMaxWidth: true,
            color: colors.surfaceContainerLow,
            shape: { cornerRadius: 18 },
            modifier: ctx.Modifier.padding(16).border(1, colors.outlineVariant.copy({ alpha: 0.65 }), { cornerRadius: 18 }),
          },
          ctx.UI.Column({ fillMaxWidth: true, padding: 14, spacing: 6 }, selected !== undefined
            ? [
                ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 6 }, [
                  ctx.UI.Icon({ name: "HubOutlined", size: 17, tint: colors.primary }),
                  ctx.UI.Text({ text: selected.title, fontSize: 14.5, fontWeight: "700", weight: 1, maxLines: 1, overflow: "ellipsis" }),
                  ui.sectionAction("memory-edit-selected", "编辑节点 ›", "", () => editMemory(selected)),
                  ui.sectionAction("memory-delete-selected", "删除", "", () => open({ type: "delete-memory", title: selected.title })),
                ]),
                ctx.UI.Text({ text: selected.content, fontSize: 12.5, color: colors.onSurfaceVariant, maxLines: 2, overflow: "ellipsis" }),
              ]
            : edge !== undefined
              ? [
                  ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 6 }, [
                    ctx.UI.Text({ text: "关系 · " + (edge.label ?? ""), fontSize: 14.5, fontWeight: "700", weight: 1 }),
                    ui.sectionAction("link-edit-selected", "编辑关系 ›", "", () => editLink(edge.id)),
                    ui.sectionAction("link-delete-selected", "删除", "", () => open({ type: "delete-link", id: edge.id })),
                  ]),
                  ctx.UI.Text({ text: `强度 ${edge.weight.toFixed(2)} ${String(edge.metadata.description ?? "")}`, fontSize: 12.5, color: colors.onSurfaceVariant }),
                ]
              : [
                  ctx.UI.Text({ text: `共 ${total} 个节点 · ${projection.graph.edges.length} 条关联`, fontSize: 13.5, fontWeight: "600" }),
                  ctx.UI.Text({ text: "点击画布中的节点或连线即可查看并编辑详情", fontSize: 12, color: colors.onSurfaceVariant }),
                ]),
        );
        body = ctx.UI.Column({ fillMaxSize: true }, [
          viewTabs,
          ...(state.busy ? [ctx.UI.LinearProgressIndicator({ fillMaxWidth: true })] : []),
          canvas,
          inspectorCard,
        ]);
      }
    }
    layers.push(
      ctx.UI.Surface(
        { key: "memory-graph-page", fillMaxSize: true, color: ctx.MaterialTheme.colorScheme.surface },
        ctx.UI.Box({ fillMaxSize: true }, [
          body,
          ctx.UI.Box(
            { modifier: ctx.Modifier.align("topCenter"), fillMaxWidth: true, paddingHorizontal: 16, paddingTop: 8 },
            floatingHeader,
          ),
        ]),
      ),
    );

  }
  if (state.panel?.type === "settings") layers.push(renderMemorySettings(ctx, target, back, key + ":settings:" + state.panelSequence));
  else if (state.panel !== null) {
    const panel = state.panel, fields = panelBody(panel), titleNode = fields.shift();
    const submit = fields.pop()!;
    const title = panel.type === "memory" ? panel.draft.originalTitle === null ? "创建记忆" : "编辑记忆" : panel.type === "link" ? panel.draft.id === null ? "创建记忆关系" : "编辑记忆关系" : panel.type === "profile" ? "用户资料 · USER.md" : panel.type === "import" ? "导入记忆 JSON" : panel.type === "export" ? "导出 JSON" : panel.type === "delete-memory" ? "删除记忆" : "删除关系";
    const confirmation = panel.type === "delete-memory" || panel.type === "delete-link";
    const formBody = panel.type === "profile" && panel.loaded
      ? ctx.UI.Column({ key: "memory-profile-body", fillMaxSize: true, paddingHorizontal: 18, paddingBottom: 8, spacing: 8 }, [
        ...messages,
        ctx.UI.TextField({ key: "memory-profile", label: "用户资料", value: panel.content, readOnly: state.busy, singleLine: false, fillMaxSize: true, weight: 1,
          decoration: { filled: false, contentPadding: { horizontal: 12, vertical: 14 }, borderColor: ctx.MaterialTheme.colorScheme.outline, cornerRadius: 8 },
          onValueChange: content => { const current = live.current.panel; if (!live.current.busy && current?.type === "profile") update({ panel: { ...current, content } }); },
        }),
      ])
      : ui.list("memory-native-form", [...messages, ...(confirmation && titleNode ? [titleNode] : []), ...fields]);
    layers.push(ui.dialog("memory-form-dialog", title, formBody, [ui.button("memory-form-cancel", "取消", back), submit], back, panel.type === "memory" || panel.type === "profile" || panel.type === "export" ? "large" : confirmation || panel.type === "import" ? "compact" : "normal", undefined, undefined, panel.type === "import" ? 360 : undefined));
  }
  return ctx.UI.Box({ key: "memory-workspace-root", fillMaxSize: true, modifier: ui.measure, onLoad: load }, layers);
}
