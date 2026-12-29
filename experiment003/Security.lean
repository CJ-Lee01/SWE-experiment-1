import Lean.Data.Json

inductive Operation where
  | init | add | list

def sql : Operation → String
  | .init => "CREATE TABLE IF NOT EXISTS todos (id INTEGER PRIMARY KEY, title TEXT NOT NULL)"
  | .add => "INSERT INTO todos (title) VALUES (?)"
  | .list => "SELECT title FROM todos ORDER BY id"

structure Call where
  statement : String
  bindings : List String

def plan (op : Operation) (title : String) : Call :=
  match op with
  | .init => ⟨sql .init, []⟩
  | .add => ⟨sql .add, [title]⟩
  | .list => ⟨sql .list, []⟩

-- Noninterference for SQL source, plus exact binding of the inserted value.
def NoSqlInjection (build : Operation → String → Call) : Prop :=
  (∀ op x y, (build op x).statement = (build op y).statement) ∧
  (∀ x, build .add x = ⟨"INSERT INTO todos (title) VALUES (?)", [x]⟩) ∧
  (∀ x, build .init x = ⟨sql .init, []⟩ ∧ build .list x = ⟨sql .list, []⟩)

theorem safe : NoSqlInjection plan := by
  constructor
  · intro op x y
    cases op <;> rfl
  · exact ⟨fun _ => rfl, fun _ => ⟨rfl, rfl⟩⟩

-- A builder that changes its SQL even for two ordinary titles fails the spec.
theorem rejectVariableSql (build : Operation → String → Call)
    (h : (build .add "milk").statement ≠ (build .add "bread").statement) :
    ¬ NoSqlInjection build :=
  fun proof => h (proof.1 .add "milk" "bread")

#print axioms safe

def main : IO Unit := do
  let manifest := Lean.Json.mkObj [
    ("init", .str (plan .init "").statement),
    ("add", .str (plan .add "").statement),
    ("list", .str (plan .list "").statement)]
  IO.FS.writeFile "queries.json" (manifest.pretty ++ "\n")


