-- ============================================
-- PASSWORD RESET SYSTEM - SIMPLE AUTO-GENERATION
-- ============================================

-- 1. Create security_questions table
CREATE TABLE IF NOT EXISTS security_questions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  question TEXT NOT NULL UNIQUE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 2. Add security question fields to profiles table
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS security_question_id UUID REFERENCES security_questions(id),
ADD COLUMN IF NOT EXISTS security_answer_hash TEXT,
ADD COLUMN IF NOT EXISTS show_online_status BOOLEAN DEFAULT TRUE,
ADD COLUMN IF NOT EXISTS allow_direct_messages BOOLEAN DEFAULT TRUE,
ADD COLUMN IF NOT EXISTS show_phone_number BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS show_email BOOLEAN DEFAULT FALSE;

-- 3. Create password_reset_tokens table
CREATE TABLE IF NOT EXISTS password_reset_tokens (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  temp_password_hash TEXT NOT NULL,
  expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
  used BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 4. Insert predefined security questions
INSERT INTO security_questions (question) VALUES
  ('What is your mother''s maiden name?'),
  ('What was the name of your first pet?'),
  ('What city were you born in?'),
  ('What is your favorite food?'),
  ('What was the name of your elementary school?'),
  ('What is your favorite color?'),
  ('What was your childhood nickname?'),
  ('What is the name of your best friend?')
ON CONFLICT (question) DO NOTHING;

-- 5. Create function to verify security answer and generate temp password
CREATE OR REPLACE FUNCTION verify_security_answer_and_generate_token(
  p_email TEXT,
  p_answer TEXT
)
RETURNS TABLE (
  success BOOLEAN,
  temp_password TEXT,
  message TEXT
) 
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_user_id UUID;
  v_answer_hash TEXT;
  v_temp_password TEXT;
  v_temp_password_hash TEXT;
  v_expires_at TIMESTAMP WITH TIME ZONE;
BEGIN
  -- Find user by email
  SELECT au.id, p.security_answer_hash
  INTO v_user_id, v_answer_hash
  FROM auth.users au
  JOIN profiles p ON p.id = au.id
  WHERE au.email = p_email;

  -- Check if user exists
  IF v_user_id IS NULL THEN
    RETURN QUERY SELECT FALSE, NULL::TEXT, 'User not found';
    RETURN;
  END IF;

  -- Check if security answer is set
  IF v_answer_hash IS NULL THEN
    RETURN QUERY SELECT FALSE, NULL::TEXT, 'Security question not set';
    RETURN;
  END IF;

  -- Verify security answer (case-insensitive comparison)
  IF v_answer_hash != crypt(LOWER(TRIM(p_answer)), v_answer_hash) THEN
    RETURN QUERY SELECT FALSE, NULL::TEXT, 'Incorrect security answer';
    RETURN;
  END IF;

  -- Generate 12-digit temporary password
  v_temp_password := LPAD(FLOOR(RANDOM() * 1000000000000)::TEXT, 12, '0');
  v_temp_password_hash := crypt(v_temp_password, gen_salt('bf'));
  v_expires_at := NOW() + INTERVAL '12 hours';

  -- Invalidate any existing tokens for this user
  UPDATE password_reset_tokens
  SET used = TRUE
  WHERE user_id = v_user_id AND used = FALSE;

  -- Create new token
  INSERT INTO password_reset_tokens (user_id, temp_password_hash, expires_at)
  VALUES (v_user_id, v_temp_password_hash, v_expires_at);

  -- Return success with temp password
  RETURN QUERY SELECT TRUE, v_temp_password, 'Temporary password generated successfully';
END;
$$;

-- 6. Create function to login with temporary password
CREATE OR REPLACE FUNCTION login_with_temp_password(
  p_email TEXT,
  p_temp_password TEXT
)
RETURNS TABLE (
  success BOOLEAN,
  user_id UUID,
  message TEXT
) 
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_user_id UUID;
  v_token_id UUID;
  v_temp_password_hash TEXT;
  v_expires_at TIMESTAMP WITH TIME ZONE;
  v_used BOOLEAN;
BEGIN
  -- Find user by email
  SELECT au.id INTO v_user_id
  FROM auth.users au
  WHERE au.email = p_email;

  -- Check if user exists
  IF v_user_id IS NULL THEN
    RETURN QUERY SELECT FALSE, NULL::UUID, 'User not found';
    RETURN;
  END IF;

  -- Find valid token
  SELECT id, temp_password_hash, expires_at, used
  INTO v_token_id, v_temp_password_hash, v_expires_at, v_used
  FROM password_reset_tokens
  WHERE user_id = v_user_id
    AND used = FALSE
    AND expires_at > NOW()
  ORDER BY created_at DESC
  LIMIT 1;

  -- Check if token exists
  IF v_token_id IS NULL THEN
    RETURN QUERY SELECT FALSE, NULL::UUID, 'No valid temporary password found';
    RETURN;
  END IF;

  -- Verify temporary password
  IF v_temp_password_hash != crypt(p_temp_password, v_temp_password_hash) THEN
    RETURN QUERY SELECT FALSE, NULL::UUID, 'Incorrect temporary password';
    RETURN;
  END IF;

  -- Mark token as used
  UPDATE password_reset_tokens
  SET used = TRUE
  WHERE id = v_token_id;

  -- Return success
  RETURN QUERY SELECT TRUE, v_user_id, 'Login successful with temporary password';
END;
$$;

-- 7. Enable RLS
ALTER TABLE security_questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE password_reset_tokens ENABLE ROW LEVEL SECURITY;

-- 8. Create RLS policies
CREATE POLICY "Anyone can read security questions"
  ON security_questions FOR SELECT
  USING (true);

CREATE POLICY "Users can view their own tokens"
  ON password_reset_tokens FOR SELECT
  USING (auth.uid() = user_id);

-- 9. Grant permissions
GRANT SELECT ON security_questions TO anon, authenticated;
GRANT SELECT ON password_reset_tokens TO authenticated;

-- 10. Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_password_reset_tokens_user_id 
  ON password_reset_tokens(user_id);
CREATE INDEX IF NOT EXISTS idx_password_reset_tokens_expires_at 
  ON password_reset_tokens(expires_at);
CREATE INDEX IF NOT EXISTS idx_profiles_security_question 
  ON profiles(security_question_id);
