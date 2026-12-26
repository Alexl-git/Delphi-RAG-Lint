unit DRagLint.Charts.AskJson;

{ 2.8 ASK28: the document of `drag-lint ask --json` (drag-lint/ask/1). Pure: AskVerb collects the lines, this unit
  only shapes them. }

interface

type
  /// <summary>What one `ask --json` run has to say.</summary>
  /// <remarks>A value record. Arrays may be empty; they are written as empty arrays.</remarks>
  TAskDocument = record
    /// <summary>The question id as typed.</summary>
    Question: string;
    /// <summary>--target as typed.</summary>
    Target: string;
    /// <summary>--to as typed; '' when not given.</summary>
    ToRoutine: string;
    /// <summary>The verb's exit code: 0 answered, 1 refused or nothing found.</summary>
    ExitCode: Integer;
    /// <summary>The refusal, without the 'ask-report: ' prefix; '' when answered.</summary>
    Message: string;
    /// <summary>The lines the text answer prints.</summary>
    Answer: TArray<string>;
    /// <summary>What the run noted on stderr about overloads.</summary>
    Notes: TArray<string>;
    /// <summary>The answer as data, one JSON object; '' for a question that has none (all but knowledge-map).</summary>
    Report: string;
  end;

/// <summary>The one line of JSON for a run.</summary>
/// <param name="pDoc">The run.</param>
/// <returns>An object with schema, question, target, to, found, exit_code, message, notes and answer, and with report when there is one.</returns>
function AskDocumentText(const pDoc: TAskDocument): string;

implementation

uses
  System.JSON;

const
  ASK_SCHEMA = 'drag-lint/ask/1';

function StringArray(const pItems: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Item: string in pItems do Result.Add(Item);
end;

function AskDocumentText(const pDoc: TAskDocument): string;
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  try
    Doc.AddPair('schema', ASK_SCHEMA);
    Doc.AddPair('question', pDoc.Question);
    Doc.AddPair('target', pDoc.Target);
    Doc.AddPair('to', pDoc.ToRoutine);
    Doc.AddPair('found', TJSONBool.Create(pDoc.ExitCode = 0));
    Doc.AddPair('exit_code', TJSONNumber.Create(pDoc.ExitCode));
    Doc.AddPair('message', pDoc.Message);
    Doc.AddPair('notes', StringArray(pDoc.Notes));
    Doc.AddPair('answer', StringArray(pDoc.Answer));
    if pDoc.Report <> '' then
      Doc.AddPair('report', TJSONObject.ParseJSONValue(pDoc.Report));
    Result:= Doc.ToJSON;
  finally
    Doc.Free;
  end;
end;

end.
