///|
/// 无限展开阅读树页面：嵌套分支卡片，逐层 LLM 衍生。
fn children_of(nodes : Array[TreeNode], parent_id : String) -> Array[TreeNode] {
  let out : Array[TreeNode] = []
  for n in nodes {
    if n.parent_id == parent_id {
      out.push(n)
    }
  }
  out
}

///|
fn view_tree_node(
  model : Model,
  emit : Emit[Msg],
  node : TreeNode,
  saved_ids : Array[String],
  due_ids : Array[String],
) -> Html {
  let kids = children_of(model.data.nodes, node.id)
  let collapsed = model.tree_collapsed.contains(node.id)
  let expanding = model.tree_expanding == node.id
  let busy = model.tree_expanding != ""
  let kind_label = match node.kind {
    @lib.WordNode => "单词"
    _ => "段落"
  }
  let actions : Array[Html] = []
  if expanding {
    actions.push(
      @html.button(
        class="btn btn-ghost small-btn",
        disabled=true,
        "LLM 生成中…",
      ),
    )
  } else {
    actions.push(
      @html.button(
        class="btn btn-primary small-btn",
        disabled=busy,
        on_click=emit(TreeExpand(node.id)),
        "衍生分支",
      ),
    )
  }
  if !kids.is_empty() {
    actions.push(
      @html.button(
        class="btn btn-ghost small-btn",
        on_click=emit(TreeToggle(node.id)),
        if collapsed {
          "展开 (\{kids.length()})"
        } else {
          "折叠 (\{kids.length()})"
        },
      ),
    )
  }
  actions.push(
    @html.button(
      class="btn btn-danger small-btn",
      on_click=emit(TreeDelete(node.id)),
      "删除",
    ),
  )
  let card_children : Array[Html] = [
    @html.div(class="tree-head", [
      @html.div(class="row wrap", [
        badge(kind_label, "tree-kind"),
        @html.div(class="tree-label", node.label),
      ]),
      @html.div(class="row wrap", actions),
    ]),
  ]
  if node.en != "" {
    card_children.push(
      @html.div(
        class="tree-text",
        tokenized_text_marked(node.en, emit, [], saved_ids, due_ids),
      ),
    )
  } else {
    card_children.push(
      @html.div(
        class="muted small-note",
        "这是单词根节点。点击「衍生分支」，让 LLM 围绕该单词生成一段延伸阅读。",
      ),
    )
  }
  if node.zh != "" {
    card_children.push(
      @html.div(class="translation compact", [
        @html.span(class="translation-label", "译文"),
        @html.div(class="translation-text", node.zh),
      ]),
    )
  }
  let wrapper : Array[Html] = [@html.div(class="tree-card", card_children)]
  if !collapsed && !kids.is_empty() {
    let sub : Array[Html] = []
    for k in kids {
      sub.push(view_tree_node(model, emit, k, saved_ids, due_ids))
    }
    wrapper.push(@html.div(class="tree-children", sub))
  }
  @html.div(class="tree-node", wrapper)
}

///|
fn view_tree(model : Model, emit : Emit[Msg]) -> Html {
  let (saved_ids, due_ids) = learning_marks(model)
  let roots = children_of(model.data.nodes, "")
  let current_root = {
    let mut found : TreeNode? = None
    for r in roots {
      if r.id == model.tree_root_id {
        found = Some(r)
      }
    }
    if found is None && !roots.is_empty() {
      found = Some(roots[0])
    }
    found
  }
  let root_chips : Array[Html] = []
  for r in roots {
    let active = match current_root {
      Some(cr) => cr.id == r.id
      None => false
    }
    root_chips.push(
      chip(truncate_label(r.label), active, emit(TreeSelectRoot(r.id))),
    )
  }
  let head_children : Array[Html] = [
    section_head("无限阅读树", [
      @html.span(class="muted", "共 \{model.data.nodes.length()} 个节点"),
      if roots.is_empty() {
        @html.nothing
      } else {
        @html.button(
          class="btn btn-ghost",
          on_click=emit(ExportTreeMarkdown),
          "导出 Markdown",
        )
      },
    ]),
    @html.div(
      class="muted small-note",
      "选一个单词或段落作为根节点，点「衍生分支」生成下一层英文段落，可无限延伸；树中的单词同样可点查，生词本与到期词自动高亮。",
    ),
  ]
  if !root_chips.is_empty() {
    head_children.push(@html.div(class="row wrap", root_chips))
  }
  let page_children : Array[Html] = [
    @html.div(class="card is-primary", head_children),
    error_line(model.tree_error),
  ]
  match current_root {
    Some(root) =>
      page_children.push(
        @html.div(class="card tree-card-root", [
          @html.div(class="tree-wrap", [
            view_tree_node(model, emit, root, saved_ids, due_ids),
          ]),
        ]),
      )
    None =>
      page_children.push(
        @html.div(class="card", [
          empty_hint(
            "还没有阅读树。可以在「英文阅读解析」中点击某段的「加入阅读树」，或在查词弹层点击「加入阅读树」，也可以在词库中查任意单词后加入阅读树。",
          ),
          @html.div(class="row wrap", [
            btn("去英文阅读", emit(Nav(Reader)), "btn-primary"),
            btn("去词库查词", emit(Nav(Wordbooks)), "btn-ghost"),
          ]),
        ]),
      )
  }
  @html.div(class="page-stack", page_children)
}
