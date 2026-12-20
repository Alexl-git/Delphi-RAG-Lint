unit LocalTime;

interface

uses
  System.SysUtils, System.DateUtils, System.Classes, Data.DB, System.IniFiles, System.JSON;

type
  TJob = class
  private
    FStart: TDateTime;
    FDeadline: TDateTime;
    FOther: TDateTime;
    FStamp: TDateTime;
  public
    procedure Run;
    function Elapsed: Int64;
    function Expired: Boolean;
    function Days: Integer;
    procedure Mixed(AWhen: TDateTime);
    procedure Save(AQuery: TDataSet; AIni: TIniFile; AJson: TJSONObject; AParams: TParams);
    procedure Quiet(ALog: TStrings; AQuery: TDataSet);
  end;

implementation

procedure TJob.Run;
var
  LStart: TDateTime;
  LSecs: Double;
begin
  FStart := Now;
  FOther := TDateTime.NowUTC;
  FDeadline := IncSecond(Now, 30);
  LStart := Now;
  Sleep(10);
  LSecs := (Now - LStart) * SecsPerDay; // NEAR-MISS start and end in one routine, another rule's
  if LSecs > 1 then Sleep(1);
  if MilliSecondsBetween(Now, LStart) > 5 then Sleep(1); // NEAR-MISS start and end in one routine, another rule's
end;

function TJob.Elapsed: Int64;
begin
  Result := SecondsBetween(FStart, System.SysUtils.Now); // FIRE local-time-as-instant duration
end;

function TJob.Expired: Boolean;
begin
  Result := Now > FDeadline; // FIRE local-time-as-instant duration
end;

function TJob.Days: Integer;
begin
  Result := DaysBetween(Now, FStart); // NEAR-MISS whole days
end;

procedure TJob.Mixed(AWhen: TDateTime);
begin
  if MinutesBetween(Now, AWhen) > 5 then Sleep(1); // NEAR-MISS a planned local time
  if MinutesBetween(TDateTime.NowUTC, FOther) > 5 then Sleep(1); // NEAR-MISS both UTC
  FStamp := FOther + 1; // NEAR-MISS no clock read
end;

procedure TJob.Save(AQuery: TDataSet; AIni: TIniFile; AJson: TJSONObject; AParams: TParams);
var
  LNow: TDateTime;
begin
  AQuery.FieldByName('CHANGED').AsDateTime := Now; // FIRE local-time-as-instant stored
  LNow := Now;
  AQuery.FieldByName('CREATED').AsDateTime := LNow; // FIRE local-time-as-instant stored
  AParams.ParamByName('AT').AsDateTime := Now; // FIRE local-time-as-instant stored
  AIni.WriteDateTime('run', 'last', Now); // FIRE local-time-as-instant stored
  AJson.AddPair('at', DateToISO8601(Now)); // FIRE local-time-as-instant labelled
  AJson.AddPair('unix', DateTimeToUnix(Now)); // FIRE local-time-as-instant labelled
  AJson.AddPair('text', DateTimeToStr(Now)); // FIRE local-time-as-instant sent
end;

procedure TJob.Quiet(ALog: TStrings; AQuery: TDataSet);
var
  LNow: TDateTime;
begin
  ALog.Add(DateTimeToStr(Now)); // NEAR-MISS a line for a person
  ALog.SaveToFile('log-' + FormatDateTime('yyyymmdd', Now) + '.txt'); // NEAR-MISS a file name
  ALog.Add(DateToISO8601(Now, False)); // NEAR-MISS carries the offset
  ALog.Add(IntToStr(DateTimeToUnix(Now, False))); // NEAR-MISS converted from local
  AQuery.FieldByName('DAY').AsDateTime := Date; // NEAR-MISS a calendar day
  AQuery.FieldByName('CHANGED').AsDateTime := TDateTime.NowUTC; // NEAR-MISS UTC
  AQuery.FieldByName('CHANGED').AsDateTime := TTimeZone.Local.ToUniversalTime(Now); // NEAR-MISS converted
  LNow := Now;
  LNow := IncMinute(LNow, -5);
  AQuery.FieldByName('CHANGED').AsDateTime := LNow; // NEAR-MISS assigned twice, not followed
end;

end.
