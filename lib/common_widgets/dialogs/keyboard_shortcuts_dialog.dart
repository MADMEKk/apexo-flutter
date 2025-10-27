import 'package:apexo/services/localization/locale.dart';
import 'package:apexo/utils/keyboard_shortcuts.dart';
import 'package:fluent_ui/fluent_ui.dart';

/// Dialog showing keyboard shortcuts
class KeyboardShortcutsDialog extends StatelessWidget {
  const KeyboardShortcutsDialog({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final shortcuts = KeyboardShortcuts.getShortcutHelp();
    
    return ContentDialog(
      title: Text(txt('keyboardShortcuts')),
      content: SizedBox(
        width: 400,
        height: 300,
        child: ListView.builder(
          itemCount: shortcuts.length,
          itemBuilder: (context, index) {
            final shortcut = shortcuts[index];
            return ListTile(
              title: Row(
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(
                      shortcut.keys,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    child: Text(shortcut.description),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        Button(
          child: Text(txt('close')),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
