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
interface WorkspaceState { data: MemoryGraphResult | null; panel: MemoryPanel | null; busy: boolean; error: string; notice: string; query: string; appliedQuery: string; searchIds: string[] | null; folder: string; page: number; searchResult: MemorySearchDebug | null; selected: string | null; selectedEdge: string | null; linkSource: string | null; linking: boolean; panelSequence: number; viewMode: "list" | "graph"; fabMenuOpen: boolean }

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
  const { state, live, update } = uiState<WorkspaceState>(ctx, key, { data: null, panel: target.initial === "settings" ? { type: "settings" } : target.initial === "profile" ? { type: "profile", content: "", loaded: false } : null, busy: false, error: "", notice: "", query: "", appliedQuery: "", searchIds: null, folder: "*", page: 0, searchResult: null, selected: null, selectedEdge: null, linkSource: null, linking: false, panelSequence: 0, viewMode: "list", fabMenuOpen: false });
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
    const isGraph = state.viewMode === "graph";
    const searchActive = state.appliedQuery !== "";
    const searchControl = ctx.UI.Row(
      {
        fillMaxWidth: true,
        height: 42,
        paddingHorizontal: 14,
        verticalAlignment: "center",
        spacing: 8,
        modifier: ctx.Modifier
          .clip({ cornerRadius: 14 })
          .background(colors.surfaceContainerLow.copy({ alpha: 0.86 }))
          .border(searchActive ? 1.5 : 1.2, searchActive ? colors.primary : colors.outlineVariant.copy({ alpha: 0.85 }), { cornerRadius: 14 }),
      },
      [
        ctx.UI.Icon({ name: "Search", size: 17, tint: state.appliedQuery !== "" ? colors.primary : colors.onSurfaceVariant }),
        ctx.UI.TextField({
          key: "memory-search-query",
          placeholder: isGraph ? "在图谱中定位节点..." : "搜索记忆或语义召回...",
          decoration: { borderless: true, isDense: true, contentPadding: { horizontal: 0, vertical: 8 } },
          style: { fontSize: 13.5 },
          value: state.query,
          readOnly: state.busy,
          singleLine: true,
          imeAction: "search",
          weight: 1,
          onValueChange: query => update({ query }),
          onSubmitted: query => { if (live.current.busy) return; update({ query }); return search(); },
        }),
        ...(state.query === "" ? [] : [
          ui.iconButton("memory-search-clear", "清除搜索", "Close", () => update({ query: "", appliedQuery: "", searchIds: null, searchResult: null, page: 0, selected: null, selectedEdge: null, linkSource: null })),
          ui.sectionAction("memory-search", "检索", "", search),
        ]),
      ],
    );
    const topControls = ctx.UI.Box(
      { fillMaxWidth: true, paddingHorizontal: 16, paddingTop: 6, paddingBottom: 10 },
      searchControl,
    );

    let body: ComposeNode;
    if (data === null || projection === null) {
      body = ctx.UI.Column({ fillMaxSize: true }, [
        topControls,
        ui.list("memory-loading", [...messages, ui.text(state.busy ? "正在读取记忆库…" : "记忆库未加载成功，未开放写入。"), ui.button("memory-load-retry", "重试", () => act(refresh))]),
      ]);
    } else {
      const folders = ctx.useMemo(key + ":folders", () => [...new Set(["", ...data.items.map(item => item.folderPath ?? "")])].sort(), [data]);
      const total = filtered!.items.length, pages = Math.max(1, Math.ceil(total / MEMORY_GRAPH_PAGE_SIZE));
      function changePage(next: number): void { update({ page: next, selected: null, selectedEdge: null, linkSource: null }); }
      const scores = new Map(state.searchResult?.candidates.map(hit => [hit.memory.uuid, hit]) ?? []);

      if (state.viewMode === "list") {
        const filters = ctx.UI.Column({ fillMaxWidth: true, paddingHorizontal: 16, paddingBottom: 10, spacing: 8 }, [
          ctx.UI.FlowRow({ fillMaxWidth: true, spacing: 7, runSpacing: 6 }, [
            { id: "*", label: `全部 ${data.items.length}` },
            ...folders.map(folder => ({ id: folder, label: folder === "" ? "根目录" : folder })),
          ].map(f => {
            const active = state.folder === f.id;
            return ctx.UI.Surface(
              {
                key: "memory-folder-chip:" + (f.id === "" ? "root" : f.id),
                color: active ? colors.onSurface : colors.surfaceContainerLow.copy({ alpha: 0.82 }),
                shape: { cornerRadius: 999 },
                modifier: active ? undefined : ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.55 }), { cornerRadius: 999 }),
                onClick: () => {
                  update({ folder: f.id, page: 0, selected: null, selectedEdge: null, linkSource: null });
                  if (live.current.appliedQuery !== "") void search();
                },
              },
              ctx.UI.Text({
                text: f.label,
                fontSize: 12.5,
                fontWeight: active ? "600" : "500",
                color: active ? colors.surface : colors.onSurfaceVariant,
                paddingHorizontal: 12,
                paddingVertical: 6,
              }),
            );
          })),
          ...(state.searchResult ? [
            ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center" }, [
              ctx.UI.Text({ text: `语义召回命中 ${total} 条（阈值 ${state.searchResult.relevanceThreshold}）`, fontSize: 12, color: colors.onSurfaceVariant, weight: 1 }),
              ui.sectionAction("memory-search-reset", "清空筛选", "", () => update({ query: "", appliedQuery: "", searchIds: null, searchResult: null, page: 0 })),
            ]),
          ] : []),
          ...(state.linking ? [
            ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center" }, [
              ctx.UI.Text({ text: state.linkSource === null ? "链接模式 · 请点击第一条记忆" : "链接模式 · 请点击目标记忆", fontSize: 12.5, color: colors.primary, weight: 1 }),
              ui.sectionAction("memory-link-cancel", "退出", "", () => update({ linking: false, linkSource: null })),
            ]),
          ] : []),
          ...(state.panel === null ? messages : []),
        ]);

        const listNodes: ComposeNode[] = [];
        for (let idx = 0; idx < projection.items.length; idx++) {
          const item = projection.items[idx];
          const hit = scores.get(item.uuid);
          const relCount = data.graph.edges.filter(e => e.sourceId === item.uuid || e.targetId === item.uuid).length;
          const isSelected = selected?.uuid === item.uuid || state.linkSource === item.uuid;
          const folderLabel = (item.folderPath ?? "") === "" ? "根目录" : item.folderPath!;
          const isCore = item.importance >= 0.75;
          listNodes.push(
            ctx.UI.Surface(
              {
                key: "memory-select:" + item.uuid,
                fillMaxWidth: true,
                color: isSelected ? colors.primaryContainer.copy({ alpha: 0.28 }) : colors.surfaceContainerLow.copy({ alpha: 0.82 }),
                shape: { cornerRadius: 16 },
                modifier: ctx.Modifier.border(
                  isSelected ? 1.4 : 1,
                  isSelected ? colors.primary : colors.outlineVariant.copy({ alpha: 0.58 }),
                  { cornerRadius: 16 },
                ),
                onClick: () => select("memory", item.uuid),
              },
              ctx.UI.Column({ fillMaxWidth: true, paddingHorizontal: 14, paddingVertical: 13, spacing: 6 }, [
                ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 7 }, [
                  ...(isCore ? [ctx.UI.Box({ width: 6, height: 6, modifier: ctx.Modifier.clip({ type: "circle" }).background(colors.primary) })] : []),
                  ctx.UI.Text({ text: item.title, fontSize: 14.5, fontWeight: "600", color: colors.onSurface, weight: 1, maxLines: 2, overflow: "ellipsis" }),
                ]),
                ctx.UI.Text({ text: item.content, fontSize: 12.5, lineHeight: 1.5, color: colors.onSurfaceVariant, maxLines: 2, overflow: "ellipsis" }),
                ctx.UI.FlowRow({ fillMaxWidth: true, spacing: 6, runSpacing: 4, itemVerticalAlignment: "center" }, [
                  ...(hit ? [
                    ctx.UI.Surface(
                      { color: colors.primary.copy({ alpha: 0.12 }), shape: { cornerRadius: 6 } },
                      ctx.UI.Text({ text: `相关度 ${Math.round(hit.score * 100)}%`, fontSize: 11, fontWeight: "600", color: colors.primary, paddingHorizontal: 7, paddingVertical: 2 }),
                    ),
                  ] : []),
                  ctx.UI.Surface(
                    { color: colors.surfaceContainerHigh.copy({ alpha: 0.72 }), shape: { cornerRadius: 6 } },
                    ctx.UI.Text({ text: folderLabel, fontSize: 11, color: colors.onSurfaceVariant, paddingHorizontal: 7, paddingVertical: 2 }),
                  ),
                  ...(relCount > 0 ? [
                    ctx.UI.Surface(
                      { color: colors.surfaceContainerHigh.copy({ alpha: 0.72 }), shape: { cornerRadius: 6 } },
                      ctx.UI.Text({ text: `${relCount} 条关联`, fontSize: 11, color: colors.onSurfaceVariant, paddingHorizontal: 7, paddingVertical: 2 }),
                    ),
                  ] : []),
                ]),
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

        body = ctx.UI.Column({ fillMaxSize: true }, [
          topControls,
          filters,
          ...(state.busy ? [ctx.UI.LinearProgressIndicator({ fillMaxWidth: true })] : []),
          ui.list("memory-inspector-list", [...listNodes, ...(listNodes.length === 0 ? [ui.note(state.searchResult ? "没有达到聊天检索阈值的记忆" : "暂无匹配的记忆，点击右下角 + 新建")] : [])]),
        ]);
      } else {
        const canvas = ctx.UI.Box(
          { key: "memory-canvas", weight: 1, fillMaxWidth: true, paddingHorizontal: 16, paddingBottom: 16 },
          ctx.UI.Surface(
            {
              fillMaxSize: true,
              color: colors.surfaceContainerLow,
              shape: { cornerRadius: 20 },
              modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.65 }), { cornerRadius: 20 }),
            },
            ctx.UI.Box({ fillMaxSize: true }, [
              ...(state.panel === null ? [renderMemoryGraph(ctx, key + ":canvas", { data: projection, selected: state.linkSource ?? state.selected, selectedEdge: state.selectedEdge, theme: ctx.Theme.getCurrent() }, select, error => update({ error }))] : []),
              ctx.UI.Box(
                { modifier: ctx.Modifier.align("topStart"), padding: 12 },
                ctx.UI.Surface(
                  {
                    color: colors.surface.copy({ alpha: 0.92 }),
                    shape: { cornerRadius: 999 },
                    modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.7 }), { cornerRadius: 999 }),
                  },
                  ctx.UI.Text({ text: `${total} 个节点 · ${projection.graph.edges.length} 条关联`, fontSize: 11.5, color: colors.onSurfaceVariant, paddingHorizontal: 10, paddingVertical: 5 }),
                ),
              ),
              ...(selected !== undefined || edge !== undefined ? [
                ctx.UI.Box(
                  { modifier: ctx.Modifier.align("bottomCenter"), fillMaxWidth: true, padding: 12 },
                  ctx.UI.Surface(
                    {
                      key: "memory-inspector",
                      fillMaxWidth: true,
                      color: colors.surface.copy({ alpha: 0.95 }),
                      shape: { cornerRadius: 16 },
                      shadowElevation: 6,
                      modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.7 }), { cornerRadius: 16 }),
                    },
                    ctx.UI.Column({ fillMaxWidth: true, padding: 14, spacing: 6 }, selected !== undefined
                      ? [
                          ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 6 }, [
                            ctx.UI.Text({ text: selected.title, fontSize: 14, fontWeight: "700", weight: 1, maxLines: 1, overflow: "ellipsis" }),
                            ui.sectionAction("memory-edit-selected", "编辑 ›", "", () => editMemory(selected)),
                            ui.sectionAction("memory-delete-selected", "删除", "", () => open({ type: "delete-memory", title: selected.title })),
                          ]),
                          ctx.UI.Text({ text: selected.content, fontSize: 12.5, color: colors.onSurfaceVariant, maxLines: 2, overflow: "ellipsis" }),
                        ]
                      : [
                          ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 6 }, [
                            ctx.UI.Text({ text: "关系 · " + (edge!.label ?? ""), fontSize: 14, fontWeight: "700", weight: 1 }),
                            ui.sectionAction("link-edit-selected", "编辑 ›", "", () => editLink(edge!.id)),
                            ui.sectionAction("link-delete-selected", "删除", "", () => open({ type: "delete-link", id: edge!.id })),
                          ]),
                          ctx.UI.Text({ text: `强度 ${edge!.weight.toFixed(2)} ${String(edge!.metadata.description ?? "")}`, fontSize: 12.5, color: colors.onSurfaceVariant }),
                        ]),
                  ),
                ),
              ] : []),
            ]),
          ),
        );
        body = ctx.UI.Column({ fillMaxSize: true }, [
          topControls,
          ...(state.busy ? [ctx.UI.LinearProgressIndicator({ fillMaxWidth: true })] : []),
          canvas,
        ]);
      }
    }
    const fabMenuItem = (itemKey: string, icon: string, label: string, onClick: () => void, primary = false, enabled = true): ComposeNode =>
      ctx.UI.Row(
        {
          key: itemKey,
          fillMaxWidth: true,
          height: 36,
          paddingHorizontal: 11,
          spacing: 9,
          verticalAlignment: "center",
          onClick: enabled ? () => { update({ fabMenuOpen: false }); onClick(); } : undefined,
        },
        [
          ctx.UI.Icon({ name: icon, size: 16, tint: !enabled ? colors.onSurfaceVariant.copy({ alpha: 0.35 }) : (primary ? colors.primary : colors.onSurface) }),
          ctx.UI.Text({ text: label, fontSize: 13, fontWeight: primary ? "600" : "500", color: !enabled ? colors.onSurfaceVariant.copy({ alpha: 0.35 }) : (primary ? colors.primary : colors.onSurface) }),
        ],
      );
    const fabOverlay: ComposeNode[] = data !== null && projection !== null && state.panel === null ? [
      ...(state.fabMenuOpen ? [
        ctx.UI.Surface(
          { key: "memory-fab-scrim", fillMaxSize: true, color: colors.scrim.copy({ alpha: 0.28 }), onClick: () => update({ fabMenuOpen: false }) },
          ctx.UI.Box({ fillMaxSize: true }),
        ),
      ] : []),
      ctx.UI.Column(
        { modifier: ctx.Modifier.align("bottomEnd"), padding: 18, spacing: 12, horizontalAlignment: "end" },
        [
          ...(state.fabMenuOpen ? [
            ctx.UI.Surface(
              {
                key: "memory-fab-menu",
                width: 190,
                color: colors.surface,
                shape: { cornerRadius: 16 },
                shadowElevation: 10,
                modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.5 }), { cornerRadius: 16 }),
              },
              ctx.UI.Column({ fillMaxWidth: true, padding: 6, spacing: 1 }, [
                fabMenuItem("memory-create", "Add", "新建记忆", () => editMemory(null), true),
                ctx.UI.Box({ fillMaxWidth: true, height: 1, paddingHorizontal: 8 }, ctx.UI.Box({ fillMaxSize: true, modifier: ctx.Modifier.background(colors.outlineVariant.copy({ alpha: 0.45 })) })),
                fabMenuItem("memory-view-toggle", isGraph ? "FormatListBulleted" : "HubOutlined", isGraph ? "切换列表视图" : "切换图谱视图", () => update({ viewMode: isGraph ? "list" : "graph", selected: null, selectedEdge: null })),
                ...(data.items.length > 1 ? [fabMenuItem("memory-link-toggle", "HubOutlined", state.linking ? "退出链接模式" : "建立记忆链接", () => update({ linking: !live.current.linking, linkSource: null }))] : []),
                fabMenuItem("memory-user-profile", "PersonOutline", "用户资料 (USER.md)", () => open({ type: "profile", content: "", loaded: false })),
                fabMenuItem("memory-settings-open", "Tune", "记忆设置", () => open({ type: "settings" })),
                fabMenuItem("memory-refresh", "Refresh", "刷新记忆库", () => { void act(refresh); }),
                fabMenuItem("memory-import", "Upload", "导入记忆 JSON", () => open({ type: "import", strategy: "SKIP", content: "" })),
                fabMenuItem("memory-export", "Download", "导出记忆 JSON", () => { void act(async () => { const result = await uiRequest({ action: "exportMemory", ownerKey }); if (alive.current) open({ type: "export", name: "memory-backup.json", content: result.content }); }); }),
                ctx.UI.Box({ fillMaxWidth: true, height: 1, paddingHorizontal: 8 }, ctx.UI.Box({ fillMaxSize: true, modifier: ctx.Modifier.background(colors.outlineVariant.copy({ alpha: 0.45 })) })),
                fabMenuItem("memory-back", "ArrowBack", "返回记忆首页", () => { if (!live.current.busy) close(); }),
              ]),
            ),
          ] : []),
          ctx.UI.FloatingActionButton({
            key: "memory-fab",
            shape: { cornerRadius: 999 },
            icon: state.fabMenuOpen ? "Close" : "Add",
            onClick: () => update({ fabMenuOpen: !live.current.fabMenuOpen }),
          }),
        ],
      ),
    ] : [];

    layers.push(
      ctx.UI.Surface(
        { key: "memory-graph-page", fillMaxSize: true, color: colors.surface.copy({ alpha: 0 }) },
        ctx.UI.Box({ fillMaxSize: true }, [body, ...fabOverlay]),
      ),
    );
    if (selected !== undefined && state.viewMode === "list" && state.panel === null) {
      const relations = data?.graph.edges.filter(item => item.sourceId === selected.uuid || item.targetId === selected.uuid) ?? [];
      const itemByUuid = new Map((data?.items ?? []).map(item => [item.uuid, item]));
      const itemById = new Map((data?.items ?? []).map(item => [item.id, item]));
      const folderLabel = (selected.folderPath ?? "") === "" ? "根目录" : selected.folderPath!;
      const detailSections: ComposeNode[] = [
        ctx.UI.Surface(
          {
            fillMaxWidth: true,
            color: colors.surfaceContainerLow.copy({ alpha: 0.78 }),
            shape: { cornerRadius: 14 },
            modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.58 }), { cornerRadius: 14 }),
          },
          ctx.UI.Text({ text: selected.content, fontSize: 13.5, lineHeight: 1.58, color: colors.onSurface, padding: 14 }),
        ),
        ctx.UI.FlowRow({ fillMaxWidth: true, spacing: 8, runSpacing: 6 }, [
          `目录 ${folderLabel}`,
          `重要度 ${selected.importance.toFixed(2)}`,
          `可信度 ${selected.credibility.toFixed(2)}`,
          `来源 ${selected.source === "manual" ? "手动" : selected.source}`,
        ].map(meta => ctx.UI.Surface(
          {
            color: colors.surfaceContainerHigh.copy({ alpha: 0.85 }),
            shape: { cornerRadius: 8 },
            modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.35 }), { cornerRadius: 8 }),
          },
          ctx.UI.Text({ text: meta, fontSize: 11.5, color: colors.onSurfaceVariant, paddingHorizontal: 10, paddingVertical: 5 }),
        ))),
        ...(relations.length === 0 ? [] : [
          ctx.UI.Text({ text: `关联记忆 (${relations.length})`, fontSize: 12.5, fontWeight: "600", color: colors.onSurfaceVariant }),
          ctx.UI.Surface(
            {
              fillMaxWidth: true,
              color: colors.surfaceContainerLow.copy({ alpha: 0.78 }),
              shape: { cornerRadius: 14 },
              modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.58 }), { cornerRadius: 14 }),
            },
            ctx.UI.Column({ fillMaxWidth: true }, relations.map((relation, idx) => {
              const peerId = relation.sourceId === selected.uuid ? relation.targetId : relation.sourceId;
              const peer = itemByUuid.get(peerId) ?? itemById.get(peerId);
              return ctx.UI.Column({ fillMaxWidth: true }, [
                ...(idx > 0 ? [ctx.UI.Box({ fillMaxWidth: true, height: 1, modifier: ctx.Modifier.background(colors.outlineVariant.copy({ alpha: 0.4 })) })] : []),
                ctx.UI.Row({ fillMaxWidth: true, paddingHorizontal: 12, paddingVertical: 9, spacing: 8, verticalAlignment: "center" }, [
                  ctx.UI.Text({ text: peer?.title ?? "关联记忆", fontSize: 13, fontWeight: "500", weight: 1, maxLines: 1, overflow: "ellipsis" }),
                  ctx.UI.Surface(
                    { color: colors.primary.copy({ alpha: 0.1 }), shape: { cornerRadius: 6 } },
                    ctx.UI.Text({ text: `${relation.label ?? "关联"} · ${relation.weight.toFixed(2)}`, fontSize: 11, color: colors.primary, paddingHorizontal: 7, paddingVertical: 2 }),
                  ),
                  ui.iconButton("link-delete:" + relation.id, "删除关系", "DeleteOutline", () => open({ type: "delete-link", id: relation.id })),
                ]),
              ]);
            })),
          ),
        ]),
      ];
      const needsScroll = selected.content.length > 260 || relations.length > 2;
      const scrollHeight = ui.size.height > 0 ? Math.min(440, Math.max(240, Math.round(ui.size.height * 0.52))) : 380;
      const detailBody = needsScroll
        ? ctx.UI.Box(
            { fillMaxWidth: true, height: scrollHeight },
            ctx.UI.LazyColumn(
              { key: "memory-detail-scroll", fillMaxSize: true },
              detailSections.map((sectionNode, idx) => ctx.UI.Box({ key: "memory-detail-sec:" + idx, fillMaxWidth: true, paddingBottom: 10 }, sectionNode)),
            ),
          )
        : ctx.UI.Column({ fillMaxWidth: true, spacing: 12 }, detailSections);
      layers.push(
        ctx.UI.Surface(
          {
            key: "memory-detail-backdrop",
            fillMaxSize: true,
            color: colors.scrim.copy({ alpha: 0.44 }),
            onClick: () => update({ selected: null }),
          },
          ctx.UI.Box(
            { fillMaxSize: true, contentAlignment: "bottomCenter", paddingTop: 64 },
            ctx.UI.Surface(
              {
                key: "memory-detail-sheet",
                fillMaxWidth: true,
                color: colors.surface.copy({ alpha: 0.96 }),
                shape: { topStart: 26, topEnd: 26 },
                shadowElevation: 16,
                modifier: ctx.Modifier
                  .clip({ topStart: 26, topEnd: 26 })
                  .border(1, colors.outlineVariant.copy({ alpha: 0.45 }), { topStart: 26, topEnd: 26 }),
                onClick: () => {},
              },
              ctx.UI.Column({ fillMaxWidth: true, paddingHorizontal: 18, paddingTop: 10, paddingBottom: 20, spacing: 12 }, [
                ctx.UI.Box({ fillMaxWidth: true, contentAlignment: "center" }, ctx.UI.Box({ width: 38, height: 4, modifier: ctx.Modifier.clip({ cornerRadius: 999 }).background(colors.outlineVariant.copy({ alpha: 0.85 })) })),
                ctx.UI.Row({ fillMaxWidth: true, verticalAlignment: "center", spacing: 10 }, [
                  ctx.UI.Text({ text: selected.title, fontSize: 16.5, fontWeight: "700", color: colors.onSurface, weight: 1, maxLines: 2, overflow: "ellipsis" }),
                  ui.iconButton("memory-detail-close", "关闭", "Close", () => update({ selected: null })),
                ]),
                detailBody,
                ctx.UI.Row({ fillMaxWidth: true, spacing: 8, verticalAlignment: "center" }, [
                  ctx.UI.Box({ weight: 1.3 }, ui.primary("memory-edit-selected", "编辑记忆", () => editMemory(selected))),
                  ctx.UI.Surface(
                    {
                      key: "memory-add-link-selected",
                      weight: 1,
                      height: 38,
                      color: colors.surfaceContainerLow.copy({ alpha: 0.9 }),
                      shape: { cornerRadius: 999 },
                      modifier: ctx.Modifier.border(1, colors.outlineVariant.copy({ alpha: 0.75 }), { cornerRadius: 999 }),
                      onClick: () => newLink(selected.title),
                    },
                    ctx.UI.Box(
                      { fillMaxSize: true, contentAlignment: "center" },
                      ctx.UI.Text({ text: "添加关联", fontSize: 13, fontWeight: "600", color: colors.onSurface }),
                    ),
                  ),
                  ui.iconButton("memory-delete-selected", "删除", "DeleteOutline", () => open({ type: "delete-memory", title: selected.title })),
                ]),
              ]),
            ),
          ),
        ),
      );
    }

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
