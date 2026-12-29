import Lean.Data.Json

-- Only for ordinary HTML text nodes (the contents of li and p).
def special : List Char := ['&', '<', '>', '"', '\'']

def encodeChar (c : Char) : List Char :=
  if c = '&' then "&amp;".toList
  else if c = '<' then "&lt;".toList
  else if c = '>' then "&gt;".toList
  else if c = '"' then "&quot;".toList
  else if c = '\'' then "&#x27;".toList
  else [c]

def escapeText (s : String) : String :=
  String.ofList (s.toList.flatMap encodeChar)

-- In HTML data state a literal '<' is required to open markup.
def NoXssInHtmlText (render : String → String) : Prop :=
  ∀ s, '<' ∉ (render s).toList

theorem charSafe (c : Char) : '<' ∉ encodeChar c := by
  unfold encodeChar
  repeat' first | split | decide
  simp only [List.mem_singleton]
  exact Ne.symm (by assumption)

theorem textSafe : NoXssInHtmlText escapeText := by
  intro s
  simp only [escapeText, String.toList_ofList, List.mem_flatMap]
  rintro ⟨c, _, h⟩
  exact charSafe c h

-- Python str.translate passes through every character absent from the table.
theorem unchanged (c : Char) (h : c ∉ special) : encodeChar c = [c] := by
  simp [special] at h
  simp [encodeChar, h]

#print axioms textSafe
#print axioms unchanged

def main : IO Unit := do
  let table := Lean.Json.mkObj (special.map fun c =>
    (String.singleton c, .str (String.ofList (encodeChar c))))
  IO.FS.writeFile "html-escapes.json" (table.pretty ++ "\n")


