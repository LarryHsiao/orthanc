import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'jira_draft.dart';

const jiraTokenPage =
    'https://id.atlassian.com/manage-profile/security/api-tokens';

/// The Jira fields in Settings, editing [draft]. Greyed out while link
/// preview is off, since no ticket is asked for then.
class JiraSection extends StatelessWidget {
  const JiraSection({super.key, required this.draft, required this.enabled});

  static const siteKey = Key('jiraSiteField');
  static const emailKey = Key('jiraEmailField');
  static const tokenKey = Key('jiraTokenField');

  final JiraDraft draft;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final caption = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: Colors.grey);
    final outcome = draft.outcome;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._heading(caption),
        ..._field(
          'Site URL',
          siteKey,
          draft.siteField,
          hint: 'https://yourteam.atlassian.net',
          error: enabled && draft.siteInvalid
              ? 'Enter an https address.'
              : null,
        ),
        ..._field('Email', emailKey, draft.emailField),
        ..._tokenField(),
        _actions(),
        if (outcome != null) Text(outcome, style: caption),
      ],
    );
  }

  List<Widget> _heading(TextStyle? caption) => [
    const Text('Jira ticket preview'),
    Text(
      'Hovering a ticket link on this site asks Jira with your token.',
      style: caption,
    ),
    const SizedBox(height: 8),
  ];

  List<Widget> _tokenField() => _field(
    'API token',
    tokenKey,
    draft.tokenField,
    hint: draft.hasSavedToken ? 'saved — type to replace' : null,
    secret: true,
  );

  Widget _actions() {
    return Wrap(
      spacing: 4,
      children: [
        TextButton(
          onPressed: () => launchUrl(Uri.parse(jiraTokenPage)),
          child: const Text('Create a token ↗'),
        ),
        TextButton(
          onPressed: enabled && draft.canTest ? draft.testConnection : null,
          child: const Text('Test connection'),
        ),
        TextButton(
          onPressed: enabled && draft.canRemove ? draft.remove : null,
          child: const Text('Remove'),
        ),
      ],
    );
  }

  List<Widget> _field(
    String label,
    Key key,
    TextEditingController controller, {
    String? hint,
    String? error,
    bool secret = false,
  }) {
    return [
      Text(label),
      const SizedBox(height: 4),
      TextField(
        key: key,
        controller: controller,
        enabled: enabled,
        obscureText: secret,
        enableSuggestions: !secret,
        autocorrect: false,
        decoration: InputDecoration(hintText: hint, errorText: error),
      ),
      const SizedBox(height: 16),
    ];
  }
}
