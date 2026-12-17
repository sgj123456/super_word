///|
/// 将阅读树导出为 Markdown 文本。
fn hashes_for_depth(depth : Int32) -> String {
  let n = if depth + 1 > 6 { 6 } else { depth + 1 }
  let sb = StringBuilder()
  for _ in 0..<n {
    sb.write_char('#')
  }
  sb.to_string()
}

///|
fn md_children(nodes : Array[TreeNode], parent_id : String) -> Array[TreeNode] {
  let out : Array[TreeNode] = []
  for n in nodes {
    if n.parent_id == parent_id {
      out.push(n)
    }
  }
  out
}

///|
fn render_tree_md(
  nodes : Array[TreeNode],
  node : TreeNode,
  depth : Int32,
  sb : StringBuilder,
) -> Unit {
  if depth > 30 {
    return
  }
  let hashes = hashes_for_depth(depth)
  sb.write_string("\{hashes} \{node.label}\n\n")
  let kind_label = match node.kind {
    WordNode => "单词"
    ParagraphNode => "段落"
  }
  sb.write_string("> 类型：\{kind_label}\n\n")
  if node.en != "" {
    sb.write_string(node.en)
    sb.write_string("\n\n")
  }
  if node.zh != "" {
    sb.write_string("**译文：** \{node.zh}\n\n")
  }
  for child in md_children(nodes, node.id) {
    render_tree_md(nodes, child, depth + 1, sb)
  }
}

///|
/// 以 root_id 为根导出整棵阅读树的 Markdown；找不到根节点时返回空字符串。
pub fn tree_to_markdown(nodes : Array[TreeNode], root_id : String) -> String {
  let mut root : TreeNode? = None
  for n in nodes {
    if n.id == root_id {
      root = Some(n)
    }
  }
  match root {
    None => ""
    Some(r) => {
      let sb = StringBuilder()
      render_tree_md(nodes, r, 0, sb)
      sb.to_string().trim_end().to_owned() + "\n"
    }
  }
}
