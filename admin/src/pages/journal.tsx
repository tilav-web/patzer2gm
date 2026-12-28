import { AuditList } from "@/components/audit-list"
import { Page } from "@/components/layout"
import { Loaded, MoreButton, useList } from "@/components/list"
import { api } from "@/lib/api"

/** Serverdagi PAGE_SIZE bilan bir xil: server/src/audit.rs */
export const useAudit = () => useList("audit", 50, api.audit)

export function JournalPage() {
  const audit = useAudit()
  return (
    <Page title="Jurnal">
      <Loaded query={audit}>
        {(entries) => <AuditList entries={entries} />}
      </Loaded>
      <MoreButton query={audit} />
    </Page>
  )
}
