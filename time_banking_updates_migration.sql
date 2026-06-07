-- Migration to update time_banking_requests table
-- This adds requester_name, provider_name, and provider_message columns

-- Add requester_name column
ALTER TABLE time_banking_requests 
ADD COLUMN IF NOT EXISTS requester_name VARCHAR(255);

-- Add provider_name column
ALTER TABLE time_banking_requests 
ADD COLUMN IF NOT EXISTS provider_name VARCHAR(255);

-- Add provider_message column
ALTER TABLE time_banking_requests 
ADD COLUMN IF NOT EXISTS provider_message TEXT;

-- Populate requester_name from existing profiles
UPDATE time_banking_requests tbr
SET requester_name = p.display_name
FROM profiles p
WHERE tbr.requester_id = p.id
AND tbr.requester_name IS NULL;

-- Populate provider_name from existing profiles where provider_id is not null
UPDATE time_banking_requests tbr
SET provider_name = p.display_name
FROM profiles p
WHERE tbr.provider_id = p.id
AND tbr.provider_name IS NULL;

-- Update RLS policies to allow viewing all open requests
DROP POLICY IF EXISTS "Users can view time banking requests they're involved in" ON time_banking_requests;

CREATE POLICY "Users can view time banking requests" ON time_banking_requests 
FOR SELECT USING (
    -- Users can see their own requests (as requester or provider)
    auth.uid() = requester_id OR 
    auth.uid() = provider_id OR 
    -- Users can see all open requests with no provider assigned
    (status = 'open' AND provider_id IS NULL)
);

-- Ensure users can still create and update requests
DROP POLICY IF EXISTS "Users can create time banking requests" ON time_banking_requests;
CREATE POLICY "Users can create time banking requests" ON time_banking_requests 
FOR INSERT WITH CHECK (auth.uid() = requester_id);

DROP POLICY IF EXISTS "Users can update time banking requests they're involved in" ON time_banking_requests;
CREATE POLICY "Users can update time banking requests" ON time_banking_requests 
FOR UPDATE USING (
    auth.uid() = requester_id OR 
    auth.uid() = provider_id OR
    -- Allow users to accept open requests (become provider)
    (status = 'open' AND provider_id IS NULL)
);
