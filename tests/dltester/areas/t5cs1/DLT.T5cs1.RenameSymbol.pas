unit DLT.T5cs1.RenameSymbol;

/// <summary>Twin of run_rename_symbol.ps1: `rename --kind symbol` (refactor) over the indexed tests\refactor\rename fixtures: the dry run of Subject.TSubject.Foo -&gt; Bar shows the declaration and the caller site (two or more "Foo -&gt; Bar" lines), --json gives an edit set of two or more entries with line / old / new, and a reserved word as the target (`--to begin`) is refused with "reserved word".</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1. Every engine call is a SPAWNED engine; the fixture folder is indexed in place into a scratch DB. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_symbol.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1RenameSymbolTest = class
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
    procedure T1RenameSymbolCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T5cs1.Common;

const
  ID_01 = 'dry-run shows decl rename Foo->Bar';
  ID_02 = 'dry-run shows the caller site';
  ID_03 = 'json edit set non-empty';
  ID_04 = 'json edit has line/col/old/new';
  ID_05 = 'refuses reserved-word target';

procedure TDLT5cs1RenameSymbolTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1rensym');
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    var Db: string:= Fx.P('rename.sqlite');
    TT3.Go(Fx, ['index', TDLPaths.Repo('tests\refactor\rename'), '--db', Db]);
    var Dry: string:= TT3.Go(Fx, ['rename', '--kind', 'symbol', '--name', 'Subject.TSubject.Foo', '--to', 'Bar', '--db', Db]).StdOut;
    FRec.Add(ID_01, C4Rx(Dry, 'Foo -> Bar'));
    FRec.Add(ID_02, TT5.CsCount(Dry, 'Foo -> Bar') >= 2);
    var J: TJSONValue:= TT5.Parse(TT3.Go(Fx, ['rename', '--kind', 'symbol', '--name', 'Subject.TSubject.Foo', '--to', 'Bar', '--json', '--db', Db]).StdOut, Keep);
    var Cnt: Integer:= (if J is TJSONArray then TJSONArray(J).Count else 0);
    FRec.Add(ID_03, Cnt >= 2, 'edits=' + IntToStr(Cnt));
    FRec.Add(ID_04, (Cnt >= 1) and (TJSONArray(J).Items[0].FindValue('line') <> nil) and SameText(TT5.JStr(TJSONArray(J).Items[0], 'old'), 'Foo')
      and SameText(TT5.JStr(TJSONArray(J).Items[0], 'new'), 'Bar'));
    FRec.Add(ID_05, C4Rx(TT3.Go(Fx, ['rename', '--kind', 'symbol', '--name', 'Subject.TSubject.Foo', '--to', 'begin', '--db', Db]).Both, 'reserved word'));
  finally
    Keep.Free;
    Fx.Free;
  end;
end;

procedure TDLT5cs1RenameSymbolTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1RenameSymbolTest.T1RenameSymbolCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameSymbolCheck', [ID_01, ID_02, ID_03, ID_04, ID_05]);
  TDUnitX.RegisterTestFixture(TDLT5cs1RenameSymbolTest);

end.
