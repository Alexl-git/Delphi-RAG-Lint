unit DLT.T4fs13.QueryDeclContains;

/// <summary>Twin of run_query_decl_contains.ps1: `query find --decl-contains` matches the DECLARING SOURCE LINE and nothing else. Arm 1 MATCH (a property with `stored IsColorStored default clWindow` is found by both clauses), arm 2 CONTROL (the same phrase in a COMMENT and in a STRING LITERAL must not match; the decoys are proved present), arm 3 NARROWING (a bare --decl-contains refuses with exit 2 and names the flags), arm 4 NEGATIVE (a phrase in no declaration exits 1), arm 5 LIBRARY (the note's own query against a SCRATCH COPY of library-Win32-D13.sqlite; skipped with a reason when the library is absent).</summary>
/// <remarks>Twin of run_query_decl_contains.ps1. 14 checks as the runner (1:1); arm 5 passes with a SKIP note exactly when the runner prints its [SKIP] (no library at the runner's -LibDb default). The library is only copied (TT4fDb.ScratchCopy) and the engine is given the copy. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_decl_contains.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13QueryDeclContainsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1DeclContainsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs13.Common;

const
  LibSource = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@5e60 -- REVIEWED 2026-12-09 DTEST4F: the runner's -LibDb default; only copied into the run's scratch folder, never given to an engine
  IdLib1 = 'library-Win32 answers the query that sent two readers to grep';
  IdLib2 = 'and the answer is not truncated';
  Phrase = 'stored IsColorStored';

function DeclSource: string;
begin
  Result:= string.Join(#13#10, [
    'unit Decl;', '', 'interface', '', 'uses', '  Vcl.Graphics;', '', 'type', '  TReal = class', '  private', '    FColor: TColor;',
    '    function IsColorStored: Boolean;', '    procedure SetColor(AValue: TColor);', '  published',
    '    property Color: TColor read FColor write SetColor stored IsColorStored default clWindow;', '  end;', '',
    '  TDecoy = class', '  private', '    FCaption: string;', '    // stored IsColorStored default clWindow -- named in a COMMENT only',
    '  published', '    property Caption: string read FCaption write FCaption;', '  end;', '', 'implementation', '',
    'function TReal.IsColorStored: Boolean;', 'begin', '  Result := FColor <> clWindow;', 'end;', '',
    'procedure TReal.SetColor(AValue: TColor);', 'begin', '  FColor := AValue;', 'end;', '', 'procedure Mention;', 'begin',
    '  // and once more as a STRING LITERAL, which is what --text DOES index',
    '  Writeln(''stored IsColorStored default clWindow'');', 'end;', '', 'end.']);
end;

function Merged(const pR: TDLProcResult): string;
begin
  Result:= pR.StdOut + pR.StdErr;
end;

procedure TDLT4fs13QueryDeclContainsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-decl');
  try
    var Work: string:= Fx.P('decl');
    TDirectory.CreateDirectory(TPath.Combine(Work, '_D-RAG'));
    TT4s13.WriteAscii(TPath.Combine(Work, 'Decl.pas'), DeclSource);
    var Db: string:= TT4fDb.Guard(TPath.Combine(Work, '_D-RAG\Decl.sqlite'));
    TT3.Go(Fx, ['index', Work, '--db', Db]);

    // arm 1 -- MATCH
    var R: TDLProcResult:= TT3.Go(Fx, ['query', 'find', '--decl-contains', Phrase, '--kind', 'property', '--db', Db]);
    var Out1: string:= Merged(R);
    FRec.Add('the `stored` clause finds TReal.Color', TT4s13.RxI(Out1, 'TReal\.Color'), Out1);
    FRec.Add('exit 0 when there are matches', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('the declaration itself is printed as evidence', TT4s13.RxI(Out1, 'property Color: TColor read FColor'));
    var Out2: string:= Merged(TT3.Go(Fx, ['query', 'find', '--decl-contains', 'default clWindow', '--kind', 'property', '--db', Db]));
    FRec.Add('the `default` clause finds it too', TT4s13.RxI(Out2, 'TReal\.Color'));

    // arm 2 -- CONTROL
    FRec.Add('the COMMENT occurrence does not produce TDecoy.Caption', not TT4s13.RxI(Out1, 'TDecoy\.Caption'), Out1);
    FRec.Add('the STRING LITERAL occurrence produces no routine match', not TT4s13.RxI(Out1, 'Mention'));
    var Src: string:= TFile.ReadAllText(TPath.Combine(Work, 'Decl.pas'));
    FRec.Add('FIXTURE: the comment decoy is present in the source', TT4s13.RxI(Src, '// stored IsColorStored'));
    FRec.Add('FIXTURE: the string-literal decoy is present in the source', TT4s13.RxI(Src, 'Writeln\(''stored IsColorStored'));

    // arm 3 -- NARROWING
    R:= TT3.Go(Fx, ['query', 'find', '--decl-contains', Phrase, '--db', Db]);
    var Bare: string:= Merged(R);
    FRec.Add('exit 2, not a silent full scan', R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('and it NAMES the flags that would narrow it', TT4s13.RxI(Bare, '--kind') and TT4s13.RxI(Bare, '--name') and TT4s13.RxI(Bare, '--unit'), Bare);

    // arm 4 -- NEGATIVE
    R:= TT3.Go(Fx, ['query', 'find', '--decl-contains', 'stored IsNeverStored', '--kind', 'property', '--db', Db]);
    FRec.Add('exit 1 when nothing matches', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('and it says so rather than printing nothing', TT4s13.RxI(Merged(R), '0 match\(es\)'));

    // arm 5 -- LIBRARY (a scratch copy; skipped with a reason when absent)
    if TFile.Exists(LibSource) then
    begin
      TDirectory.CreateDirectory(TPath.Combine(Work, 'lib'));
      var Copy: string:= TT4fDb.Guard(TT4fDb.ScratchCopy(LibSource, TPath.Combine(Work, 'lib')));
      var Lib: string:= Merged(TT3.Go(Fx, ['query', 'find', '--decl-contains', 'stored IsFontStored', '--kind', 'property', '--db', Copy]));
      FRec.Add(IdLib1, TT4s13.RxI(Lib, 'stored IsFontStored'), TT4s13.FirstLine(Lib));
      FRec.Add(IdLib2, not TT4s13.RxI(Lib, 'INCOMPLETE'));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13QueryDeclContainsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13QueryDeclContainsTest.T1DeclContainsCheck(const pId: string);
begin
  if ((pId = IdLib1) or (pId = IdLib2)) and not TFile.Exists(LibSource) then
    Assert.Pass('SKIP: library index not present at ' + LibSource + ' -- arm 5 did not run.');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DeclContainsCheck', ['the `stored` clause finds TReal.Color', 'exit 0 when there are matches', 'the declaration itself is printed as evidence',
    'the `default` clause finds it too', 'the COMMENT occurrence does not produce TDecoy.Caption', 'the STRING LITERAL occurrence produces no routine match',
    'FIXTURE: the comment decoy is present in the source', 'FIXTURE: the string-literal decoy is present in the source', 'exit 2, not a silent full scan',
    'and it NAMES the flags that would narrow it', 'exit 1 when nothing matches', 'and it says so rather than printing nothing', IdLib1, IdLib2]);
  TDUnitX.RegisterTestFixture(TDLT4fs13QueryDeclContainsTest);

end.
