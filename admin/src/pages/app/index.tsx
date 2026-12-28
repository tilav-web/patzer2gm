import { useQuery } from "@tanstack/react-query"

import { Page } from "@/components/layout"
import { Loaded } from "@/components/list"
import { api } from "@/lib/api"
import { Features } from "@/pages/app/features"
import { Versions } from "@/pages/app/versions"

export function AppPage() {
  const config = useQuery({ queryKey: ["config"], queryFn: api.config })
  return (
    <Page title="Ilova">
      <Loaded query={config}>
        {({ features, versions }) => (
          <>
            <Versions versions={versions} />
            <Features features={features} />
          </>
        )}
      </Loaded>
    </Page>
  )
}
