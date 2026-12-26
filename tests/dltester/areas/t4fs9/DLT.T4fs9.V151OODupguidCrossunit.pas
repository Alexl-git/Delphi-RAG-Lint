unit DLT.T4fs9.V151OODupguidCrossunit;

/// <summary>Twin of run_v151_OO_dupguid_crossunit.ps1 (1.51 lane OO, 1.68 DTEST4F slice 9): the rule duplicate-interface-guid. Two units declare interfaces with the SAME GUID literal (reported once, on the second unit); a third unit has a dual interface plus a dispinterface sharing one GUID in the SAME file (type-library shape; not reported); a fourth unit's unique GUID is not reported.</summary>
/// <remarks>Twin of run_v151_OO_dupguid_crossunit.ps1, check for check (3 labels, loop-free). Spawns the engine on a scratch fixture: `index &lt;dir&gt; --db &lt;scratch&gt;` then `lint-all --db --rule duplicate-interface-guid` (stdout only, the runner's 2&gt;$null). No real DB. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_OO_dupguid_crossunit.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9V151OODupguidCrossunitTest = class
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
    procedure T9DupguidCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdA1 = 'A1 cross-unit duplicate GUID is reported (exactly one, on the second unit)';
  IdA2 = 'A2 dual+dispinterface in one file is not reported';
  IdA3 = 'A3 unique GUID is not reported';
  IdA4 = 'A4 one COM interface described by two units is not reported';
  UnitA = 'unit uA;'#10#10'interface'#10#10'type'#10'  IAlpha = interface'#10'    [''{11111111-2222-3333-4444-555555555555}'']'#10'    procedure Go;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  UnitB = 'unit uB;'#10#10'interface'#10#10'type'#10'  IBeta = interface'#10'    [''{11111111-2222-3333-4444-555555555555}'']'#10'    procedure Stop;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  UnitC = 'unit uC;'#10#10'interface'#10#10'type'#10'  IDual = interface'#10'    [''{99999999-8888-7777-6666-555555555555}'']'#10'    procedure Run;'#10'  end;'#10 +
    '  IDualDisp = dispinterface'#10'    [''{99999999-8888-7777-6666-555555555555}'']'#10'    procedure Run;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  UnitD = 'unit uD;'#10#10'interface'#10#10'type'#10'  IUnique = interface'#10'    [''{AAAAAAAA-8888-7777-6666-555555555555}'']'#10'    procedure Solo;'#10'  end;'#10#10'implementation'#10#10'end.'#10;

  UnitE = 'unit uE;'#10#10'interface'#10#10'type'#10'  ITextBuffer = interface(IUnknown)'#10'    [''{8BA5FB08-5195-40E2-AC58-0D989C3A0102}'']'#10'    procedure Lock;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  UnitF = 'unit uF;'#10#10'interface'#10#10'type'#10'  ITextBlob = interface(IUnknown)'#10'    [''{8BA5FB08-5195-40E2-AC58-0D989C3A0102}'']'#10'    procedure Lock;'#10'  end;'#10#10'implementation'#10#10'end.'#10;

procedure TDLT4fs9V151OODupguidCrossunitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-dupguid');
  try
    var Proj: string:= Fx.P('proj');
    Fx.Put('proj\uA.pas', UnitA);
    Fx.Put('proj\uB.pas', UnitB);
    Fx.Put('proj\uC.pas', UnitC);
    Fx.Put('proj\uD.pas', UnitD);
    Fx.Put('proj\uE.pas', UnitE);
    Fx.Put('proj\uF.pas', UnitF);
    var Db: string:= TT4fDb.Guard(Fx.P('proj\_D-RAG\p.sqlite'));
    TDLProcess.Run(TT3.Exe, ['index', Proj, '--db', Db], Fx.Work);
    var Out: string:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', Db, '--rule', 'duplicate-interface-guid'], Fx.Work).StdOut;
    var Hits: TArray<string>:= nil;
    for var L: string in Out.Replace(#13#10, #10).Split([#10]) do
      if ContainsText(L, 'duplicate-interface-guid') then
        Hits:= Hits + [L];
    FRec.Add(IdA1, (Length(Hits) = 1) and C4Rx(Hits[0], 'uB\.pas'), 'hits=' + IntToStr(Length(Hits)) + ': ' + string.Join(' | ', Hits));
    FRec.Add(IdA2, not C4Rx(Out, 'uC\.pas'), Out);
    FRec.Add(IdA3, not C4Rx(Out, 'uD\.pas'), Out);
    FRec.Add(IdA4, not C4Rx(Out, 'uF\.pas'), Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9V151OODupguidCrossunitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9V151OODupguidCrossunitTest.T9DupguidCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T9DupguidCheck', [IdA1, IdA2, IdA3, IdA4]);
  TDUnitX.RegisterTestFixture(TDLT4fs9V151OODupguidCrossunitTest);

end.
