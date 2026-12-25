unit DLT.V280ask28.Fixture;

/// <summary>The small project the v280ask28 tests index: an overload set of three, an interface with an implementor,
/// an interface without one, and one string literal for `query --text`.</summary>

interface

uses
  System.SysUtils,
  DLT.D2b4.Util;

/// <summary>Stages and indexes the project in a new work folder.</summary>
/// <param name="pTag">The work folder's tag.</param>
/// <returns>The fixture; FW.Db is its index. Drop FW.Work afterwards.</returns>
function NewAskFixture(const pTag: string): TD4Fx;

implementation

uses
  System.IOUtils,
  DUnitX.TestFramework;

function NewAskFixture(const pTag: string): TD4Fx;
begin
  Result:= TD4.NewFx(pTag);
  TD4.Put(Result, 'P.dpr', ['program P;', 'uses', '  uA in ''uA.pas'',', '  uB in ''uB.pas'';', 'begin', 'end.']);
  TD4.Put(Result, 'uA.pas', [
    'unit uA;',
    'interface',
    'type',
    '  IJob = interface',
    '    procedure Execute;',
    '  end;',
    '  INobody = interface',
    '    procedure Zed;',
    '  end;',
    '  TAlpha = class',
    '  public',
    '    procedure Run; overload;',
    '    procedure Run(pCount: Integer); overload;',
    '    procedure Run(const pName: string); overload;',
    '    procedure Start;',
    '    procedure Leaf;',
    '  end;',
    'implementation',
    'procedure TAlpha.Run;',
    'begin',
    '  Leaf;',
    'end;',
    'procedure TAlpha.Run(pCount: Integer);',
    'begin',
    '  Leaf;',
    'end;',
    'procedure TAlpha.Run(const pName: string);',
    'begin',
    '  Run;',
    'end;',
    'procedure TAlpha.Start;',
    'begin',
    '  Run(1);',
    'end;',
    'procedure TAlpha.Leaf;',
    'begin',
    'end;',
    'end.']);
  TD4.Put(Result, 'uB.pas', [
    'unit uB;',
    'interface',
    'uses uA;',
    'type',
    '  TBeta = class(TInterfacedObject, IJob)',
    '    procedure Execute;',
    '    procedure Go(pA: TAlpha);',
    '  end;',
    'implementation',
    'const',
    '  CText = ''needle text'';',
    'procedure TBeta.Execute;',
    'begin',
    '  if CText = '''' then Exit;',
    'end;',
    'procedure TBeta.Go(pA: TAlpha);',
    'begin',
    '  pA.Run(''x'');',
    '  pA.Start;',
    'end;',
    'end.']);
  Result.Pas:= TPath.Combine(Result.Dir, 'uA.pas');
  Assert.AreEqual(0, TD4.IndexProject(Result, 'P.dpr'), 'the fixture did not index');
end;

end.
