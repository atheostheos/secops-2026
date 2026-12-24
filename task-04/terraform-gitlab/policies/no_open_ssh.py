# policies/no_open_ssh.py
from checkov.common.models.enums import CheckCategories, CheckResult
from checkov.terraform.checks.resource.base_resource_check import BaseResourceCheck

class NoOpenSSH(BaseResourceCheck):
    def __init__(self):
        name = "SSH port should not be open to 0.0.0.0/0"
        id = "CKV2_CUSTOM_2"
        supported_resources = ["yandex_vpc_security_group"]
        categories = [CheckCategories.NETWORKING]
        super().__init__(name=name, id=id, categories=categories,
                         supported_resources=supported_resources)

    def scan_resource_conf(self, conf):
        if "ingress" in conf:
            for rule in conf["ingress"]:
                if 22 in rule.get("port", []):
                    cidrs = rule.get("v4_cidr_blocks", [])
                    if any("0.0.0.0/0" in block for block in cidrs if isinstance(block, list)):
                        return CheckResult.FAILED
        return CheckResult.PASSED

check = NoOpenSSH()
