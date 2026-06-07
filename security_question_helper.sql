-- ============================================
-- SECURITY QUESTION HELPER FUNCTIONS
-- ============================================
-- These functions make it easier to work with security questions
-- from your Flutter app

-- 1. Function to set security question (use during registration)
CREATE OR REPLACE FUNCTION set_security_question(
  p_user_id UUID,
  p_question_id UUID,
  p_answer TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Update profile with security question and hashed answer
  UPDATE profiles
  SET 
    security_question_id = p_question_id,
    security_answer_hash = crypt(LOWER(TRIM(p_answer)), gen_salt('bf'))
  WHERE id = p_user_id;
  
  RETURN TRUE;
EXCEPTION
  WHEN OTHERS THEN
    RETURN FALSE;
END;
$$;

-- 2. Function to check if user has security question set
CREATE OR REPLACE FUNCTION has_security_question(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_has_question BOOLEAN;
BEGIN
  SELECT (security_question_id IS NOT NULL)
  INTO v_has_question
  FROM profiles
  WHERE id = p_user_id;
  
  RETURN COALESCE(v_has_question, FALSE);
END;
$$;

-- 3. Function to get user's security question by email
CREATE OR REPLACE FUNCTION get_security_question_by_email(p_email TEXT)
RETURNS TABLE (
  question_id UUID,
  question TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  SELECT sq.id, sq.question
  FROM auth.users au
  JOIN profiles p ON p.id = au.id
  JOIN security_questions sq ON sq.id = p.security_question_id
  WHERE au.email = p_email;
END;
$$;

-- 4. Function to update security question (for existing users)
CREATE OR REPLACE FUNCTION update_security_question(
  p_user_id UUID,
  p_old_answer TEXT,
  p_new_question_id UUID,
  p_new_answer TEXT
)
RETURNS TABLE (
  success BOOLEAN,
  message TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_current_answer_hash TEXT;
BEGIN
  -- Get current answer hash
  SELECT security_answer_hash
  INTO v_current_answer_hash
  FROM profiles
  WHERE id = p_user_id;
  
  -- Verify old answer
  IF v_current_answer_hash IS NULL THEN
    RETURN QUERY SELECT FALSE, 'No security question set';
    RETURN;
  END IF;
  
  IF v_current_answer_hash != crypt(LOWER(TRIM(p_old_answer)), v_current_answer_hash) THEN
    RETURN QUERY SELECT FALSE, 'Incorrect current answer';
    RETURN;
  END IF;
  
  -- Update to new question and answer
  UPDATE profiles
  SET 
    security_question_id = p_new_question_id,
    security_answer_hash = crypt(LOWER(TRIM(p_new_answer)), gen_salt('bf'))
  WHERE id = p_user_id;
  
  RETURN QUERY SELECT TRUE, 'Security question updated successfully';
END;
$$;

-- 5. Function to clean up expired tokens (run periodically)
CREATE OR REPLACE FUNCTION cleanup_expired_tokens()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_deleted_count INTEGER;
BEGIN
  DELETE FROM password_reset_tokens
  WHERE expires_at < NOW() - INTERVAL '7 days';
  
  GET DIAGNOSTICS v_deleted_count = ROW_COUNT;
  RETURN v_deleted_count;
END;
$$;

-- 6. Grant permissions
GRANT EXECUTE ON FUNCTION set_security_question TO authenticated;
GRANT EXECUTE ON FUNCTION has_security_question TO authenticated;
GRANT EXECUTE ON FUNCTION get_security_question_by_email TO anon, authenticated;
GRANT EXECUTE ON FUNCTION update_security_question TO authenticated;
GRANT EXECUTE ON FUNCTION cleanup_expired_tokens TO authenticated;

-- 7. Create a scheduled job to clean up old tokens (optional)
-- This requires pg_cron extension
-- Uncomment if you want automatic cleanup

-- SELECT cron.schedule(
--   'cleanup-expired-tokens',
--   '0 2 * * *', -- Run at 2 AM daily
--   $$SELECT cleanup_expired_tokens()$$
-- );

COMMENT ON FUNCTION set_security_question IS 'Sets security question and answer for a user during registration';
COMMENT ON FUNCTION has_security_question IS 'Checks if user has a security question set';
COMMENT ON FUNCTION get_security_question_by_email IS 'Retrieves security question for password reset flow';
COMMENT ON FUNCTION update_security_question IS 'Allows user to change their security question';
COMMENT ON FUNCTION cleanup_expired_tokens IS 'Removes expired password reset tokens older than 7 days';
