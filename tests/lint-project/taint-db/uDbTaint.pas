unit uDbTaint;

{ 1.68 GAPS168 G-73 fixture: a database column read is a taint source by default (second-order
  injection: a value stored earlier comes back from the database into a query). Lines tagged
  HIT must carry a taint-sql-injection finding; CONTROL lines must stay silent. }

interface

uses
  Data.DB, FireDAC.Comp.Client;

type
  TDbJob = class
  private
    FSrc: TDataSet;
    FFld: TField;
  public
    procedure RunAsString;
    procedure RunValue;
    procedure RunWide;
    procedure RunAsInteger;
    procedure RunLiteral;
    procedure RunShellDb;
    procedure RunPathDb;
    procedure RunShellEnv;
    procedure RunPathEnv;
  end;

var
  GConn: TFDConnection;

implementation

procedure TDbJob.RunAsString;
begin
  GConn.ExecSQL('select * from T where N = ''' + FSrc.FieldByName('NAME').AsString + ''''); // HIT AsString
end;

procedure TDbJob.RunValue;
begin
  GConn.ExecSQL('select * from T where N = ' + FFld.Value); // HIT Value
end;

procedure TDbJob.RunWide;
begin
  GConn.ExecSQL('select * from T where N = ' + FFld.AsWideString); // HIT AsWideString
end;

procedure TDbJob.RunAsInteger;
begin
  if FFld.AsInteger > 0 then
    GConn.ExecSQL('select * from T where ID = 1'); // CONTROL AsInteger is no text source
end;

procedure TDbJob.RunLiteral;
begin
  GConn.ExecSQL('select * from T'); // CONTROL literal
end;

procedure TDbJob.RunShellDb;
begin
  ShellExecute(0, 'open', PChar(FFld.AsString), nil, nil, 1); // NOCMD a DB column feeds SQL only (owner ruling 1.68)
end;

procedure TDbJob.RunPathDb;
begin
  DeleteFile(FSrc.FieldByName('P').AsString); // NOPATH a DB column feeds SQL only (owner ruling 1.68)
end;

procedure TDbJob.RunShellEnv;
begin
  ShellExecute(0, 'open', PChar(GetEnvironmentVariable('X')), nil, nil, 1); // CMDHIT positive control: a non-DB source still reaches the sink
end;

procedure TDbJob.RunPathEnv;
begin
  DeleteFile(GetEnvironmentVariable('X')); // PATHHIT positive control: a non-DB source still reaches the sink
end;

end.