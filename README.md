# Melange: non-propagating relation incorrectly propagates in list_objects

Minimal reproduction for a bug where `list_*_objects` recursive CTE propagates results from non-propagating relations through parent TTU patterns.

## The bug

Given this model:

```
type folder
  relations
    define parent: [folder]
    define viewer: [user] or viewer from parent
    define folder_viewer: [user]
    define can_view: viewer or folder_viewer
```

`folder_viewer` is intentionally non-propagating — it has no `from parent` clause. A user with `folder_viewer` on a parent folder should NOT get `can_view` on child folders.

`check_permission` correctly denies access. But `list_folder_can_view_objects` incorrectly returns child folders because the recursive CTE treats ALL base results as propagatable parents.

## Root cause

The generated recursive CTE seeds the `accessible` set with results from all contributing relations (including `folder_viewer`), then the recursive step follows parent links from ALL accessible objects:

```sql
WITH RECURSIVE accessible(object_id, depth) AS (
    -- Base: includes folder_viewer matches (should NOT propagate)
    SELECT ... WHERE t.relation IN ('folder_viewer') ...
    UNION
    -- Base: includes viewer matches (should propagate)
    SELECT ... WHERE t.relation IN ('viewer') ...
    UNION ALL
    -- Recursive: follows parents from ALL base results indiscriminately
    SELECT child.object_id, a.depth + 1
    FROM accessible AS a
    JOIN melange_tuples AS child ON (child.relation = 'parent' AND child.subject_id = a.object_id)
)
```

## Reproduce

```bash
# Start PostgreSQL
docker compose up -d

# Run reproduction (requires melange CLI)
chmod +x reproduce.sh
./reproduce.sh
```

`check_permission` assertions pass. `list_folder_can_view_objects` assertion fails — alice sees `{child,root}` instead of `{root}`.
