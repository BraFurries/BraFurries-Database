-- Creator Studio: the artist's own order inside a queue, for boards brought from
-- other tools where the queue is arranged by hand.
-- Expansive only. NULL keeps today's rule: by request date, after the arranged ones.
ALTER TABLE creator_studio_commissions
    ADD COLUMN queue_order INT UNSIGNED NULL AFTER queue_id;
