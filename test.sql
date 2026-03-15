-- Minimal reproduction: non-propagating relation incorrectly propagates
-- through parent TTU in list_*_objects recursive CTE.
--
-- Model: can_view: viewer or folder_viewer
--        viewer: [user] or viewer from parent   (propagates)
--        folder_viewer: [user]                  (does NOT propagate)
--
-- Expected: folder_viewer on a parent should NOT give can_view on children.
-- Actual:   list_folder_can_view_objects returns children of folder_viewer parents.

BEGIN;

-- Insert tuples
-- folder:child's parent is folder:root
INSERT INTO melange_tuples (subject_type, subject_id, relation, object_type, object_id) VALUES
  ('folder', 'root',  'parent',        'folder', 'child'),
  -- alice has folder_viewer on root (non-propagating)
  ('user',   'alice', 'folder_viewer', 'folder', 'root'),
  -- bob has viewer on root (propagating)
  ('user',   'bob',   'viewer',        'folder', 'root');

-- check_permission works correctly for both users
DO $$
BEGIN
  -- Alice: can_view on root via folder_viewer ✓
  ASSERT (SELECT check_permission('user', 'alice', 'can_view', 'folder', 'root') = 1),
    'alice should have can_view on root (via folder_viewer)';

  -- Alice: CANNOT see child — folder_viewer does not propagate
  ASSERT (SELECT check_permission('user', 'alice', 'can_view', 'folder', 'child') = 0),
    'alice should NOT have can_view on child (folder_viewer does not propagate)';

  -- Bob: can_view on root via viewer ✓
  ASSERT (SELECT check_permission('user', 'bob', 'can_view', 'folder', 'root') = 1),
    'bob should have can_view on root (via viewer)';

  -- Bob: can_view on child via viewer from parent ✓
  ASSERT (SELECT check_permission('user', 'bob', 'can_view', 'folder', 'child') = 1),
    'bob should have can_view on child (viewer propagates from parent)';

  RAISE NOTICE 'All check_permission assertions passed';
END $$;

-- list_folder_can_view_objects — this is where the bug manifests
DO $$
DECLARE
  alice_results TEXT[];
  bob_results TEXT[];
BEGIN
  SELECT array_agg(object_id ORDER BY object_id)
    INTO alice_results
    FROM list_folder_can_view_objects('user', 'alice');

  SELECT array_agg(object_id ORDER BY object_id)
    INTO bob_results
    FROM list_folder_can_view_objects('user', 'bob');

  RAISE NOTICE 'alice list_objects: %', alice_results;
  RAISE NOTICE 'bob list_objects:   %', bob_results;

  -- Alice should only see root (folder_viewer does NOT propagate)
  ASSERT alice_results = ARRAY['root'],
    format('BUG: alice should see {root} but got %s — folder_viewer is propagating through parent TTU', alice_results);

  -- Bob should see both (viewer propagates through parent)
  ASSERT bob_results = ARRAY['child','root'],
    format('bob should see {child,root} but got %s', bob_results);

  RAISE NOTICE 'All list_objects assertions passed';
END $$;

ROLLBACK;
