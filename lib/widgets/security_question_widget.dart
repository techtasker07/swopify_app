import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reusable widget for security question selection
/// Can be used in registration, profile settings, etc.
class SecurityQuestionWidget extends StatefulWidget {
  final Function(String questionId, String answer) onQuestionSet;
  final String? initialQuestionId;
  final bool isRequired;

  const SecurityQuestionWidget({
    Key? key,
    required this.onQuestionSet,
    this.initialQuestionId,
    this.isRequired = true,
  }) : super(key: key);

  @override
  State<SecurityQuestionWidget> createState() => _SecurityQuestionWidgetState();
}

class _SecurityQuestionWidgetState extends State<SecurityQuestionWidget> {
  final _answerController = TextEditingController();
  List<Map<String, dynamic>> _questions = [];
  String? _selectedQuestionId;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _selectedQuestionId = widget.initialQuestionId;
    _loadQuestions();
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    try {
      final response = await Supabase.instance.client
          .from('security_questions')
          .select('id, question')
          .order('question');

      setState(() {
        _questions = List<Map<String, dynamic>>.from(response);
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading security questions: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _notifyParent() {
    if (_selectedQuestionId != null && _answerController.text.isNotEmpty) {
      widget.onQuestionSet(_selectedQuestionId!, _answerController.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Security Question Label
        Row(
          children: [
            const Icon(Icons.security, size: 20, color: Colors.grey),
            const SizedBox(width: 8),
            Text(
              'Security Question',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey[800],
              ),
            ),
            if (widget.isRequired)
              const Text(
                ' *',
                style: TextStyle(color: Colors.red, fontSize: 14),
              ),
          ],
        ),
        const SizedBox(height: 8),

        // Info text
        Text(
          'This will be used to verify your identity if you forget your password',
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
        const SizedBox(height: 12),

        // Question Dropdown
        DropdownButtonFormField<String>(
          decoration: InputDecoration(
            labelText: 'Select a question',
            prefixIcon: const Icon(Icons.help_outline),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            filled: true,
            fillColor: Colors.grey[50],
          ),
          value: _selectedQuestionId,
          items:
              _questions.map((q) {
                return DropdownMenuItem<String>(
                  value: q['id'] as String,
                  child: Text(
                    q['question'] as String,
                    style: const TextStyle(fontSize: 14),
                  ),
                );
              }).toList(),
          onChanged: (value) {
            setState(() => _selectedQuestionId = value);
            _notifyParent();
          },
          validator:
              widget.isRequired
                  ? (value) {
                    if (value == null)
                      return 'Please select a security question';
                    return null;
                  }
                  : null,
        ),
        const SizedBox(height: 16),

        // Answer Field
        TextFormField(
          controller: _answerController,
          decoration: InputDecoration(
            labelText: 'Your answer',
            hintText: 'Enter your answer',
            prefixIcon: const Icon(Icons.question_answer),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            filled: true,
            fillColor: Colors.grey[50],
          ),
          onChanged: (_) => _notifyParent(),
          validator:
              widget.isRequired
                  ? (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your answer';
                    }
                    if (value.length < 2) {
                      return 'Answer must be at least 2 characters';
                    }
                    return null;
                  }
                  : null,
        ),
        const SizedBox(height: 8),

        // Helper text
        Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: Colors.blue[700]),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Remember your answer - it\'s case-insensitive',
                style: TextStyle(fontSize: 11, color: Colors.blue[700]),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Helper function to save security question to database
Future<bool> saveSecurityQuestion({
  required String userId,
  required String questionId,
  required String answer,
}) async {
  try {
    await Supabase.instance.client.rpc(
      'set_security_question',
      params: {
        'p_user_id': userId,
        'p_question_id': questionId,
        'p_answer': answer,
      },
    );
    return true;
  } catch (e) {
    print('Error saving security question: $e');
    return false;
  }
}

/// Helper function to check if user has security question
Future<bool> hasSecurityQuestion(String userId) async {
  try {
    final result = await Supabase.instance.client.rpc(
      'has_security_question',
      params: {'p_user_id': userId},
    );
    return result == true;
  } catch (e) {
    print('Error checking security question: $e');
    return false;
  }
}
