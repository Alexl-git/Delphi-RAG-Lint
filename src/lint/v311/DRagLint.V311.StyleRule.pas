unit DRagLint.V311.StyleRule;

{ drag-lint 2.11, rules from public UI guidelines: devexpress-with-vcl-style.

  Source: https://docs.devexpress.com/VCL/405027, "Skin Interaction with VCL Styles": the skin engine and VCL styles are not compatible, the
  vendor does not recommend a VCL style in a project with DevExpress controls. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V270.Support,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: a program with DevExpress controls sets a VCL style.</summary>
  RULE_STYLE_MIX = 'devexpress-with-vcl-style';

type
  /// <summary>Looks for programs that set a VCL style and show DevExpress controls.</summary>
  /// <remarks>Give it every form with Visit first. Not thread-safe.</remarks>
  TStyleRule = class
  strict private
    FIndex: TIndexReader; { not owned }
    { unit of a form in lower case, and a DevExpress control on it }
    FControls: TDictionary<string, string>;
    class function MembersOf(const pProgram: string): TArray<string>;
    function ControlIn(const pMembers: TArray<string>): string;
  public
    /// <summary>Makes the check.</summary>
    /// <param name="pIndex">The index of the project; not owned.</param>
    constructor Create(const pIndex: TIndexReader);
    /// <summary>Frees the list of forms.</summary>
    destructor Destroy; override;
    /// <summary>Notes the first DevExpress control of a form.</summary>
    /// <param name="pForm">The form.</param>
    procedure Visit(const pForm: TVisualForm);
    /// <summary>Compares the units of each program.</summary>
    /// <returns>One finding per call that sets a style.</returns>
    function Findings: TArray<TLintFinding>;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Core.Encoding,
  DRagLint.V311.MessageText;

const
  HINT = 'hint';
  { the call does not go on beyond this line }
  MORE_LINES = 3;
  WINDOWS_STYLE = '''Windows''';
  SQL_CALLS = 'SELECT DISTINCT f.path, r.start_line, r.start_col, r.name_text FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''call'' ' +
    'AND LOWER(r.name_text) IN (''setstyle'', ''trysetstyle'') AND LOWER(COALESCE(r.receiver_text, '''')) LIKE ''%tstylemanager'' ORDER BY f.path, r.start_line';
  SQL_PROGRAMS = 'SELECT path FROM files WHERE LOWER(path) LIKE ''%.dpr'' ORDER BY path';

constructor TStyleRule.Create(const pIndex: TIndexReader);
begin
  inherited Create;
  FIndex:= pIndex;
  FControls:= TDictionary<string, string>.Create;
end;

destructor TStyleRule.Destroy;
begin
  FControls.Free;
  inherited;
end;

procedure TStyleRule.Visit(const pForm: TVisualForm);
begin
  var Vendor:= TRegEx.Create('^T(?:cx|dx)[A-Z]');
  for var Obj in pForm.Objects do
    if (Obj.Shown <> vsNoControl) and Vendor.IsMatch(Obj.ClsName) then
    begin
      FControls.AddOrSetValue(ChangeFileExt(pForm.Path, '.pas').ToLower, Format('%s (%s) on %s', [Obj.Key, Obj.ClsName, pForm.Root.ObjName]));
      Exit;
    end;
end;

{ The program and the units its file names with a path. }
class function TStyleRule.MembersOf(const pProgram: string): TArray<string>;
begin
  Result:= [pProgram.ToLower];
  if not TFile.Exists(pProgram) then
    Exit;
  var Folder:= ExtractFileDir(pProgram);
  for var Match in TRegEx.Matches(TSourceFile.TextOrSkip(pProgram), '\bin\s+''([^''\r\n]+\.pas)''', [roIgnoreCase]) do
    Result:= Result + [TPath.GetFullPath(TPath.Combine(Folder, Match.Groups[1].Value)).ToLower];
end;

function TStyleRule.ControlIn(const pMembers: TArray<string>): string;
begin
  Result:= '';
  for var Path in pMembers do
    if FControls.TryGetValue(Path, Result) then
      Exit;
end;

function TStyleRule.Findings: TArray<TLintFinding>;
begin
  Result:= nil;
  if FControls.Count = 0 then
    Exit;
  var Calls:= FIndex.Open(SQL_CALLS, []);
  try
    while not Calls.Eof do
    begin
      var Path:= Calls.Fields[0].AsString;
      var Line:= Calls.Fields[1].AsInteger;
      var Name:= Calls.Fields[3].AsString;
      var Source:= FIndex.TextOf(Path).RawOf(Line, Line + MORE_LINES);
      var At:= Pos(LowerCase(Name), LowerCase(Source));
      var Arguments:= CallArguments(Copy(Source, At + Length(Name), MaxInt));
      var Programs:= if (Arguments = nil) or SameText(Arguments[0], WINDOWS_STYLE) then nil else FIndex.Open(SQL_PROGRAMS, []);
      try
        while (Programs <> nil) and not Programs.Eof do
        begin
          var Members:= MembersOf(Programs.Fields[0].AsString);
          var Control:= if MatchText(Path, Members) then ControlIn(Members) else '';
          if Control <> '' then
          begin
            var Finding:= Default(TLintFinding);
            Finding.RuleId:= RULE_STYLE_MIX;
            Finding.Severity:= HINT;
            Finding.FilePath:= Path;
            Finding.StartLine:= Line;
            Finding.StartCol:= Calls.Fields[2].AsInteger;
            Finding.EndLine:= Line;
            Finding.EndCol:= Finding.StartCol;
            Finding.Message:= Format('%s sets a VCL style, and the program shows DevExpress controls, %s for example: the vendor says that styles and skins are not compatible.', [Name, Control]);
            Result:= Result + [Finding];
            Break;
          end;
          Programs.Next;
        end;
      finally
        Programs.Free;
      end;
      Calls.Next;
    end;
  finally
    Calls.Free;
  end;
end;

end.
