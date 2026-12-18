class_name WindowDefense
extends RefCounted

# Tuning for enemies that hold fixed posts, such as window and balcony
# defenders. When hit or suppressed enough they leave the post for nearby
# cover and hold that new cover. Machine gunners and fixed-line gunners stay
# on their weapons. Set ENABLED = false to restore the old fixed behavior.

const ENABLED: = true

# Suppression level that makes a fixed post defender leave for cover.
const LEAVE_SUPPRESSION: = 0.38

# Cover search distance around the old post.
const COVER_RADIUS: = 8.0

# Wait before another cover search if the first one fails.
const COVER_RETRY: = 1.0

# Fixed post defenders try to move to another spot after this many seconds
# of fighting, so window and room guards do not stand still for the whole fight.
const RELOCATE_INTERVAL: = 6.0

# Leave the post when the enemy has been out of sight this long in combat.
const LEAVE_UNSEEN: = 1.5

# Leave the post when the enemy gets this close, including inside the building.
const LEAVE_CLOSE: = 5.0
