unit DLT.T2c2.ContextViaCallersGuard;

/// <summary>`context` reports the sites that reach a method ONLY through the interface it implements, in BOTH formats
/// (RB-5): the markdown header "Callers via interface dispatch (IFoo.Bar): N site(s)" and the json
/// `via_dispatch` = [{via, kind, sites}]; a directly-called method has no `via_dispatch` key.</summary>
/// <remarks>Twin of tests\autotest\run_context_via_callers_guard.ps1 (5 checks -> 5 tests, same expectations;
/// N is read from `query find-callers --resolved --json` first, as in the runner). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_via_callers_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextViaCallersGuardTest = class
  strict private
    FDb: string;
    FN: Integer;
    FMarkdown: string;
    FJson: string;
    FDirectJson: string;
  public
    /// <summary>Writes and indexes the fixture and runs every call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>FC find-callers --resolved: N at least 1 via rows on TWorker.DoWork.</summary>
    [Test] procedure FindCallersHasViaRows;
    /// <summary>CX1 markdown via header = N.</summary>
    [Test] procedure MarkdownViaHeaderCountsSites;
    /// <summary>CX2 json via_dispatch names IWorker.DoWork, kind interface, sites = N.</summary>
    [Test] procedure JsonViaDispatch;
    /// <summary>CX3 control: no via_dispatch key on a directly-called method.</summary>
    [Test] procedure DirectMethodHasNoViaDispatch;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.T2c2.Common;

const
  WORK_TEXT = '''
    unit uViaWork;

    interface

    type
      IWorker = interface
        ['{6B1E2C30-0000-4000-8000-00000000C001}']
        procedure DoWork(const A: Integer);
      end;

      TWorker = class(TInterfacedObject, IWorker)
      public
        procedure DoWork(const A: Integer);
        procedure Direct;
      end;

    implementation

    procedure TWorker.DoWork(const A: Integer);
    begin
    end;

    procedure TWorker.Direct;
    begin
    end;

    end.
    ''';
  USE_TEXT = '''
    unit uViaUse;

    interface

    uses uViaWork;

    procedure UseOne(const W: IWorker);
    procedure UseTwo;
    procedure UseClass(const C: TWorker);

    implementation

    procedure UseOne(const W: IWorker);
    begin
      W.DoWork(1);
    end;

    procedure UseTwo;
    var
      W: IWorker;
    begin
      W:= TWorker.Create;
      W.DoWork(2);
    end;

    procedure UseClass(const C: TWorker);
    begin
      C.Direct;
    end;

    end.
    ''';
  IMPL_QNAME = 'uViaWork.TWorker.DoWork';
  IFACE_QNAME = 'uViaWork.IWorker.DoWork';

procedure TDLT2c2ContextViaCallersGuardTest.SetupFixture;
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ContextViaCallersGuard', Src);
  TC2.Put(Src, 'uViaWork.pas', WORK_TEXT);
  TC2.Put(Src, 'uViaUse.pas', USE_TEXT);
  FDb:= TPath.Combine(Dir, 'via.sqlite');
  TC2.Index(Src, FDb, Dir);
  var Rows: TJSONArray:= TC2.JsonArr(TDLEngine.Run(['query', 'find-callers', '--name', 'DoWork', '--resolved', '--json', '--db', FDb], Dir).StdOut);
  try
    if Rows <> nil then
      for var V: TJSONValue in Rows do
        if (V.GetValue<string>('target_qname') = IMPL_QNAME) and (V.GetValue<string>('via') = IFACE_QNAME) then
          Inc(FN);
  finally
    Rows.Free;
  end;
  FMarkdown:= TC2.Ctx(FDb, 'modify TWorker.DoWork', [], Dir).StdOut;
  FJson:= TC2.Ctx(FDb, 'modify TWorker.DoWork', [], Dir, 'json').StdOut;
  FDirectJson:= TC2.Ctx(FDb, 'modify TWorker.Direct', [], Dir, 'json').StdOut;
end;

procedure TDLT2c2ContextViaCallersGuardTest.FixtureIndexed;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLT2c2ContextViaCallersGuardTest.FindCallersHasViaRows;
begin
  Assert.IsTrue(FN >= 1, 'N=' + FN.ToString);
end;

procedure TDLT2c2ContextViaCallersGuardTest.MarkdownViaHeaderCountsSites;
begin
  Assert.IsTrue(TC2.Has(FMarkdown, '## Callers via interface dispatch \(' + IFACE_QNAME.Replace('.', '\.') + '\): ' + FN.ToString + ' site\(s\)'), 'N=' + FN.ToString);
end;

procedure TDLT2c2ContextViaCallersGuardTest.JsonViaDispatch;
begin
  var O: TJSONObject:= TC2.Json(FJson);
  try
    Assert.IsNotNull(O, 'json parses');
    var Via: TJSONArray;
    Assert.IsTrue(O.TryGetValue<TJSONArray>('via_dispatch', Via), 'via_dispatch key present: ' + TC2.Head(FJson));
    Assert.AreEqual(1, Via.Count, 'via_dispatch entries');
    Assert.AreEqual(IFACE_QNAME, Via.Items[0].GetValue<string>('via'), 'via');
    Assert.AreEqual('interface', Via.Items[0].GetValue<string>('kind'), 'kind');
    Assert.AreEqual(FN, Via.Items[0].GetValue<Integer>('sites'), 'sites');
  finally
    O.Free;
  end;
end;

procedure TDLT2c2ContextViaCallersGuardTest.DirectMethodHasNoViaDispatch;
begin
  var O: TJSONObject:= TC2.Json(FDirectJson);
  try
    Assert.IsNotNull(O, 'json parses');
    var Resolved: Boolean;
    Assert.IsTrue(O.TryGetValue<Boolean>('resolved', Resolved) and Resolved, 'resolved=true');
    Assert.IsNull(O.GetValue('via_dispatch'), 'via_dispatch key must be absent');
  finally
    O.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextViaCallersGuardTest);

end.
