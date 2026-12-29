import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Casella gialla della tabella della lavagna.
/// Toccandola si apre la tastiera con i numeri.
class CampoGialloLavagna extends StatefulWidget {
  const CampoGialloLavagna({
    super.key,
    required this.valore,
    required this.onChanged,
    this.distanza = false,
  });

  final String valore;
  final ValueChanged<String> onChanged;
  final bool distanza;

  @override
  State<CampoGialloLavagna> createState() => _CampoGialloLavagnaState();
}

class _CampoGialloLavagnaState extends State<CampoGialloLavagna> {
  late final TextEditingController _controller;
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.valore);
  }

  @override
  void didUpdateWidget(CampoGialloLavagna oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.valore != _controller.text) {
      _controller.text = widget.valore;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _apriTastiera() {
    // Se il campo è già selezionato, Android a volte non riapre la tastiera.
    _focus.requestFocus();
    SystemChannels.textInput.invokeMethod('TextInput.show');
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focus,
      textAlign: TextAlign.center,
      onTap: _apriTastiera,
      keyboardType: TextInputType.numberWithOptions(decimal: widget.distanza),
      textInputAction: TextInputAction.done,
      enableSuggestions: false,
      autocorrect: false,
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          widget.distanza ? RegExp(r'[0-9,\.]') : RegExp(r'[0-9]'),
        ),
      ],
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: Colors.yellow,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}
