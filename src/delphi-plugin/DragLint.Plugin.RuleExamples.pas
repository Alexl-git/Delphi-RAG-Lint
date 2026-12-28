unit DragLint.Plugin.RuleExamples;
{ OPTIONS311 (2.11): the short text of a rule for the Lint rules page: why it exists and one example, from rules\rule-examples.jsonl
  beside the engine, the file `drag-lint explain` reads. No window, no engine run. }

interface

uses
  System.Generics.Collections;

type
  /// <summary>What the page tells about one rule beside its title.</summary>
  TRuleExample = record
    Why  : string;
    Wrong: string;
    Right: string;
  end;

  /// <summary>Reads the examples of one engine: the file once at the first question, a rule only when it is asked for.</summary>
  /// <remarks>A missing or damaged file gives no example and no error: the page then shows title and default only.</remarks>
  TRuleExamples = class
  private
    FFile : string;
    FLines: TDictionary<string, string>;
    procedure ReadFile;
  public
    destructor Destroy; override;
    /// <summary>Takes the file to read; another file than before drops what was read.</summary>
    procedure UseFile(const pFile: string);
    /// <summary>Finds the text of a rule.</summary>
    /// <param name="pId">Id of the rule.</param>
    /// <param name="pExample">Its texts; empty when there are none.</param>
    /// <returns>True when the file has the rule.</returns>
    function TryGet(const pId: string; out pExample: TRuleExample): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON;

destructor TRuleExamples.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

procedure TRuleExamples.UseFile(const pFile: string);
begin
  if pFile = FFile then Exit;
  FFile:= pFile;
  FreeAndNil(FLines);
end;

procedure TRuleExamples.ReadFile;
const
  HEAD = '{"id":"'; { every line starts so; the rest is parsed only when it is asked for }
begin
  FLines:= TDictionary<string, string>.Create;
  if (FFile = '') or not TFile.Exists(FFile) then Exit;
  try
    for var Line: string in TFile.ReadAllLines(FFile, TEncoding.UTF8) do
      if Line.StartsWith(HEAD) then
        FLines.AddOrSetValue(Line.Substring(Length(HEAD), Line.IndexOf('"', Length(HEAD)) - Length(HEAD)).ToLower, Line);
  except  // dl:ok try-except-swallowed@2c5e -- the example is only shown beside a rule; without it the page works
    on EInOutError do FLines.Clear;
    on EFOpenError do FLines.Clear; { an engine update writes it just now: no examples this time }
  end;
end;

function TRuleExamples.TryGet(const pId: string; out pExample: TRuleExample): Boolean;
begin
  pExample:= Default(TRuleExample);
  if FLines = nil then ReadFile;
  var Line: string;
  if not FLines.TryGetValue(pId.ToLower, Line) then Exit(False);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Line);
  try
    Result:= Root is TJSONObject;
    if not Result then Exit;
    pExample.Why  := Root.GetValue<string>('why', '');
    pExample.Wrong:= Root.GetValue<string>('wrong', '');
    pExample.Right:= Root.GetValue<string>('right', '');
  finally
    Root.Free;
  end;
end;

end.
