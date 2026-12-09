unit DLT.T4fs14.ImplHeaderTypeRefs;

/// <summary>Every implementation header emits type_use refs for its parameter and return types (#39): a free routine implementation, an implementation-only free routine (parameter AND return type) and a nested routine now carry a TFoo ref on their header line, the method declaration, the free routine declaration and the method implementation header keep exactly one.</summary>
/// <remarks>Twin of run_impl_header_type_refs.ps1: 7 checks, one test case each, same fixture lines and conditions. The runner read the refs table through the engine's sqlite3.dll; the twin reads it with FireDAC SQLite (DLT.T4fs14.Common TT14Db) from a scratch index. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_impl_header_type_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14ImplHeaderTypeRefsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ImplHeaderCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.T4f.Common,
  DLT.T4fs14.Common;

const
  IdIdx = 'index exits 0';
  IdL8 = 'line 8, method declaration: 1 ref (unchanged)';
  IdL11 = 'line 11, free routine declaration: 1 ref (unchanged)';
  IdL15 = 'line 15, free routine implementation header: 1 ref';
  IdL19 = 'line 19, implementation-only function: param + return';
  IdL21 = 'line 21, nested routine param: 1 ref';
  IdL29 = 'line 29, method implementation header: 1 ref (unchanged)';
  FixtureBody =
    'unit uTr;'#10#10'interface'#10#10'type'#10'  TFoo = class end;'#10'  TBar = class'#10'    procedure M(a: TFoo);'#10'  end;'#10#10'procedure Pub(a: TFoo);'#10#10 +
    'implementation'#10#10'procedure Pub(a: TFoo);'#10'begin'#10'end;'#10#10'function Priv(a: TFoo): TFoo;'#10#10'  procedure Nest(b: TFoo);'#10'  begin'#10'  end;'#10#10 +
    'begin'#10'  Result := a;'#10'end;'#10#10'procedure TBar.M(a: TFoo);'#10'begin'#10'end;'#10#10'end.'#10;

procedure TDLT4fs14ImplHeaderTypeRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-implhdr');
  try
    var Dir: string:= Fx.P('fx');
    Fx.Put('fx\uTr.pas', FixtureBody);
    var Db: string:= TT4fDb.Guard(Fx.P('fx\fx.sqlite'));
    var Idx: TC4Res:= Fx.Run(['index', Dir, '--db', Db]);
    FRec.Add(IdIdx, Idx.Code = 0, 'exit=' + IntToStr(Idx.Code) + '; ' + Idx.Out);
    var ByLine: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
    try
      for var Row: TArray<string> in TT14Db.Rows(Db, 'SELECT start_line, COUNT(*) FROM refs WHERE name_text = ''TFoo'' AND kind = ''type_use'' GROUP BY start_line ORDER BY start_line') do
        ByLine.AddOrSetValue(StrToInt(Row[0]), StrToInt(Row[1]));
      var Got: TFunc<Integer, Integer>:= function(pLine: Integer): Integer
        begin
          if not ByLine.TryGetValue(pLine, Result) then Result:= -1;
        end;
      FRec.Add(IdL8, Got(8) = 1, 'got=' + IntToStr(Got(8)));  // dl:ok magic-literal@c5a8 -- REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
      FRec.Add(IdL11, Got(11) = 1, 'got=' + IntToStr(Got(11)));  // dl:ok magic-literal@6763 -- REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
      FRec.Add(IdL15, Got(15) = 1, 'got=' + IntToStr(Got(15)));  // dl:ok magic-literal@7bb1 -- REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
      FRec.Add(IdL19, Got(19) = 2, 'got=' + IntToStr(Got(19)));  // dl:ok large-magic-number@ad17, magic-literal@ad17 -- REVIEWED 2026-12-09 DTEST4F: fixture line / count copied from the runner check; REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
      FRec.Add(IdL21, Got(21) = 1, 'got=' + IntToStr(Got(21)));  // dl:ok large-magic-number@a0b6, magic-literal@a0b6 -- REVIEWED 2026-12-09 DTEST4F: fixture line / count copied from the runner check; REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
      FRec.Add(IdL29, Got(29) = 1, 'got=' + IntToStr(Got(29)));  // dl:ok large-magic-number@3387, magic-literal@3387 -- REVIEWED 2026-12-09 DTEST4F: fixture line / count copied from the runner check; REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
    finally
      ByLine.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14ImplHeaderTypeRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14ImplHeaderTypeRefsTest.T1ImplHeaderCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ImplHeaderCheck', [IdIdx, IdL8, IdL11, IdL15, IdL19, IdL21, IdL29]);
  TDUnitX.RegisterTestFixture(TDLT4fs14ImplHeaderTypeRefsTest);

end.
