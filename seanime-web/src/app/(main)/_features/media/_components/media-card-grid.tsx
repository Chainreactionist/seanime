import { LuffyError } from "@/components/shared/luffy-error"
import { cn } from "@/components/ui/core/styling"
import { Skeleton } from "@/components/ui/skeleton"
import React from "react"

const gridClass = cn(
    "grid grid-cols-2 min-[768px]:grid-cols-3 min-[1080px]:grid-cols-4 min-[1320px]:grid-cols-5 min-[1750px]:grid-cols-6 min-[1850px]:grid-cols-7 min-[2000px]:grid-cols-8 gap-4",
)
const gridClassMax7 = cn(
    "grid grid-cols-2 min-[768px]:grid-cols-3 min-[1080px]:grid-cols-4 min-[1320px]:grid-cols-5 min-[1750px]:grid-cols-6 min-[1850px]:grid-cols-7 min-[2000px]:grid-cols-7 gap-4",
)
const gridClassMax6 = cn(
    "grid grid-cols-2 min-[768px]:grid-cols-3 min-[1080px]:grid-cols-4 min-[1320px]:grid-cols-5 min-[1750px]:grid-cols-6 min-[1850px]:grid-cols-6 min-[2000px]:grid-cols-6 gap-4",
)
const gridClassMax5 = cn(
    "grid grid-cols-2 min-[768px]:grid-cols-3 min-[1080px]:grid-cols-4 min-[1320px]:grid-cols-5 min-[1750px]:grid-cols-5 min-[1850px]:grid-cols-5 min-[2000px]:grid-cols-5 gap-4",
)
const gridClassMax4 = cn(
    "grid grid-cols-2 min-[768px]:grid-cols-3 min-[1080px]:grid-cols-4 min-[1320px]:grid-cols-4 min-[1750px]:grid-cols-4 min-[1850px]:grid-cols-4 min-[2000px]:grid-cols-4 gap-4",
)

type MediaCardGridProps = {
    children?: React.ReactNode
    maxCol?: number
} & React.HTMLAttributes<HTMLDivElement>

export function MediaCardGrid(props: MediaCardGridProps) {

    const {
        children,
        maxCol = 8,
        ...rest
    } = props

    if (React.Children.toArray(children).length === 0) {
        return <LuffyError title={null}>
            <p>Nothing to see</p>
        </LuffyError>
    }

    return (
        <>
            <div
                data-media-card-grid
                className={cn(
                    maxCol === 7 ? gridClassMax7 : maxCol === 6 ? gridClassMax6 : maxCol === 5 ? gridClassMax5 : maxCol === 4
                        ? gridClassMax4
                        : gridClass,
                )}
                {...rest}
            >
                {children}
            </div>
        </>
    )
}

type MediaCardLazyGridProps = {
    children: React.ReactNode
    itemCount: number
    containerRef?: React.RefObject<HTMLElement | null>
    maxCol?: number
} & React.HTMLAttributes<HTMLDivElement>;

export function MediaCardLazyGrid({
    children,
    itemCount,
    ...rest
}: MediaCardLazyGridProps) {
    if (itemCount === 0) {
        return <LuffyError title={null}>
            <p>Nothing to see</p>
        </LuffyError>
    }

    if (itemCount <= 48) {
        return (
            <MediaCardGrid {...rest}>
                {children}
            </MediaCardGrid>
        )
    }

    return (
        <MediaCardLazyGridRenderer itemCount={itemCount} {...rest}>
            {children}
        </MediaCardLazyGridRenderer>
    )
}

export function MediaCardLazyGridRenderer({
    children,
    itemCount: _itemCount,
    maxCol = 8,
    ...rest
}: MediaCardLazyGridProps) {
    return (
        <div data-media-card-lazy-grid-renderer {...rest}>
            <div
                data-media-card-lazy-grid
                className={cn(
                    maxCol === 7 ? gridClassMax7 : maxCol === 6 ? gridClassMax6 : maxCol === 5 ? gridClassMax5 : maxCol === 4 ? gridClassMax4 : gridClass,
                )}
            >
                {React.Children.map(children, (child, index) => (
                    <div
                        data-media-card-lazy-grid-item
                        data-index={index}
                        key={!!(child as React.ReactElement)?.key ? (child as React.ReactElement)?.key : index}
                        style={{
                            contentVisibility: "auto",
                            containIntrinsicSize: "auto 320px",
                        }}
                    >
                        {child}
                    </div>
                ))}
            </div>
        </div>
    )
}
