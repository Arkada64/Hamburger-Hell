class_name WindowDefense
extends RefCounted

# Tuning for enemies that hold fixed posts, such as window and balcony
# defenders. When hit or suppressed enough they leave the post for nearby
# cover and hold that new cover. Machine gunners and fixed-line gunners stay
# on their weapons. Set ENABLED = false to restore the old fixed behavior.

const ENABLED: = true

# Suppression level that makes a fixed post defender leave for cover.
const LEAVE_SUPPRESSION: = 0.5

# Cover search distance around the old post.
const COVER_RADIUS: = 8.0

# Wait before another cover search if the first one fails.
const COVER_RETRY: = 1.0
