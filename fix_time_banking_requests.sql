-- Fix for time banking requests table
-- This ensures all required columns exist and policies are correct

-- First, check if requester_name column exists, if not add it
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'time_banking_requests' 
        AND column_name = 'requester_name'
    ) THEN
        ALTER TABLE time_banking_requests 
        ADD COLUMN requester_name VARCHAR(255);
        
        -- Populate requester_name from existing profiles
        UPDATE time_banking_requests tbr
        SET requester_name = p.display_name
        FROM profiles p
        WHERE tbr.requester_id = p.id
        AND tbr.requester_name IS NULL;
    END IF;
END $$;

-- Check if provider_name column exists, if not add it
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'time_banking_requests' 
        AND column_name = 'provider_name'
    ) THEN
        ALTER TABLE time_banking_requests 
        ADD COLUMN provider_name VARCHAR(255);
        
        -- Populate provider_name from existing profiles where provider_id is not null
        UPDATE time_banking_requests tbr
        SET provider_name = p.display_name
        FROM profiles p
        WHERE tbr.provider_id = p.id
        AND tbr.provider_name IS NULL;
    END IF;
END $$;

-- Check if provider_message column exists, if not add it
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'time_banking_requests' 
        AND column_name = 'provider_message'
    ) THEN
        ALTER TABLE time_banking_requests 
        ADD COLUMN provider_message TEXT;
    END IF;
END $$;

-- Update RLS policies to allow viewing all open requests
DROP POLICY IF EXISTS "Users can view time banking requests they're involved in" ON time_banking_requests;
DROP POLICY IF EXISTS "Users can view time banking requests" ON time_banking_requests;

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
DROP POLICY IF EXISTS "Users can update time banking requests" ON time_banking_requests;
CREATE POLICY "Users can update time banking requests" ON time_banking_requests 
FOR UPDATE USING (
    auth.uid() = requester_id OR 
    auth.uid() = provider_id OR
    -- Allow users to accept open requests (become provider)
    (status = 'open' AND provider_id IS NULL)
);

-- Verify the table structure
SELECT 'Table structure verification:' as info;
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'time_banking_requests' 
ORDER BY ordinal_position;