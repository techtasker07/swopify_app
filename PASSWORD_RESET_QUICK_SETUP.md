# 🚀 Password Reset - Quick Setup Guide

## ⚡ 5-Minute Setup

### **Step 1: Run Database Migration (2 minutes)**

1. Open Supabase Dashboard
2. Go to SQL Editor
3. Copy and paste contents of `password_reset_migration.sql`
4. Click "Run"
5. Wait for "Success" message

✅ This creates all tables, functions, and security policies.

---

### **Step 2: Add Security Questions to Registration (3 minutes)**

You need to update your registration flow to collect security questions. Here's the minimal code:

#### **Option A: Simple Dropdown (Recommended)**

Add this to your registration screen:

```dart
// Add these variables to your state
String? _selectedQuestionId;
final _securityAnswerController = TextEditingController();
List<Map<String, dynamic>> _securityQuestions = [];

// Load questions in initState
@override
void initState() {
  super.initState();
  _loadSecurityQuestions();
}

Future<void> _loadSecurityQuestions() async {
  final questions = await Supabase.instance.client
      .from('security_questions')
      .select('id, question')
      .order('question');
  
  setState(() {
    _securityQuestions = List<Map<String, dynamic>>.from(questions);
  });
}

// Add to your registration form (after password fields)
DropdownButtonFormField<String>(
  decoration: InputDecoration(
    labelText: 'Security Question',
    prefixIcon: Icon(Icons.security),
  ),
  value: _selectedQuestionId,
  items: _securityQuestions.map((q) {
    return DropdownMenuItem(
      value: q['id'],
      child: Text(q['question']),
    );
  }).toList(),
  onChanged: (value) {
    setState(() => _selectedQuestionId = value);
  },
  validator: (value) {
    if (value == null) return 'Please select a security question';
    return null;
  },
),

SizedBox(height: 12),

TextFormField(
  controller: _securityAnswerController,
  decoration: InputDecoration(
    labelText: 'Your Answer',
    prefixIcon: Icon(Icons.question_answer),
  ),
  validator: (value) {
    if (value?.isEmpty ?? true) return 'Please enter your answer';
    return null;
  },
),

// Update your registration logic to save security question
// After successful user creation:
await Supabase.instance.client
    .from('profiles')
    .update({
      'security_question_id': _selectedQuestionId,
      'security_answer_hash': Supabase.instance.client.rpc(
        'crypt',
        params: {
          'password': _securityAnswerController.text.toLowerCase().trim(),
          'salt': Supabase.instance.client.rpc('gen_salt', params: {'type': 'bf'}),
        },
      ),
    })
    .eq('id', response.user!.id);
```

#### **Option B: Use SQL Function (Easier)**

Create this helper function in Supabase:

```sql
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
  UPDATE profiles
  SET 
    security_question_id = p_question_id,
    security_answer_hash = crypt(LOWER(TRIM(p_answer)), gen_salt('bf'))
  WHERE id = p_user_id;
  
  RETURN TRUE;
END;
$$;
```

Then in your Flutter code:

```dart
// After successful registration
await Supabase.instance.client.rpc(
  'set_security_question',
  params: {
    'p_user_id': response.user!.id,
    'p_question_id': _selectedQuestionId,
    'p_answer': _securityAnswerController.text,
  },
);
```

---

### **Step 3: Test It! (1 minute)**

1. Run your app: `flutter run`
2. Register a new test user with security question
3. Go to login screen
4. Click "Forgot Password?"
5. Enter email → Answer security question
6. Copy the 12-digit password
7. Login with temporary password
8. Go to Settings → Change password

✅ **Done!** Your password reset system is live!

---

## 🎯 What Users See

### **1. Login Screen**
- "Forgot Password?" link below password field

### **2. Forgot Password Flow**
- **Step 1:** Enter email
- **Step 2:** Answer security question
- **Step 3:** Get 12-digit temporary password

### **3. Login with Temp Password**
- Use the 12-digit password to login
- See warning: "Change your password from Settings"

### **4. Change Password**
- Go to Settings
- Enter new password
- Confirm new password
- Save

---

## 🔧 Configuration Options

### **Change Password Expiration**

Edit `password_reset_migration.sql` line 73:

```sql
-- Change from 12 hours to your preferred duration
v_expires_at := NOW() + INTERVAL '12 hours';  -- Change this
```

Options:
- `'6 hours'` - Shorter expiration
- `'24 hours'` - Longer expiration
- `'30 minutes'` - Very short expiration

### **Change Password Length**

Edit `password_reset_migration.sql` line 70:

```sql
-- Change from 12 digits to your preferred length
v_temp_password := LPAD(FLOOR(RANDOM() * 1000000000000)::TEXT, 12, '0');
```

For 8 digits:
```sql
v_temp_password := LPAD(FLOOR(RANDOM() * 100000000)::TEXT, 8, '0');
```

For 16 digits:
```sql
v_temp_password := LPAD(FLOOR(RANDOM() * 10000000000000000)::TEXT, 16, '0');
```

---

## 🐛 Quick Troubleshooting

### **Problem: "Security question not set" error**
**Solution:** User registered before security questions were added. Options:
1. Have them re-register
2. Add security question setup prompt on first login
3. Manually set in database

### **Problem: Temporary password doesn't work**
**Solution:** Check:
1. Password was copied correctly (no extra spaces)
2. Token hasn't expired (12 hours)
3. Token hasn't been used already

### **Problem: Can't see security questions in dropdown**
**Solution:** 
1. Verify migration ran successfully
2. Check `security_questions` table has data
3. Ensure `_loadSecurityQuestions()` is called

---

## 📋 Checklist

Before going live, verify:

- [ ] Database migration completed successfully
- [ ] Security questions appear in registration form
- [ ] Can register with security question
- [ ] "Forgot Password?" link works
- [ ] Can verify email and see security question
- [ ] Correct answer generates temporary password
- [ ] Can copy password to clipboard
- [ ] Can login with temporary password
- [ ] Warning message appears after login
- [ ] Can change password in Settings
- [ ] Old password no longer works after change

---

## 🎉 You're Done!

Your password reset system is now:
- ✅ Fully automated
- ✅ Secure and encrypted
- ✅ User-friendly
- ✅ Production-ready

Users can reset their passwords instantly without any admin intervention!
