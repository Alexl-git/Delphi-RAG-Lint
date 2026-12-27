unit DRagLint.Report.FormCheckName;

{ drag-lint 2.10, Form Check: the name of the feature. It is not confirmed yet: every caption of the engine and of the DL Console takes it
  from here. No other unit is used, so a program that only starts the engine can use it too. }

interface

const
  /// <summary>The verb. The CLI dispatch and the registry entry spell it as a literal, because their guards read it there.</summary>
  FORM_CHECK_VERB = 'form-check';
  /// <summary>The name of the feature in every caption.</summary>
  FORM_CHECK_TITLE = 'Form Check';

implementation

end.