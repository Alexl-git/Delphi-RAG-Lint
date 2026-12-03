unit CMConfig2;

{ Fixture v165 CH1a: the second registering unit; ISvcB again, as a singleton. }

interface

procedure RegisterMore;

implementation

uses
  CMIntf, CMImpls;

procedure RegisterMore;
begin
  GlobalContainer.RegisterType<TSvcB2>.Implements<ISvcB>.AsSingleton;
end;

end.